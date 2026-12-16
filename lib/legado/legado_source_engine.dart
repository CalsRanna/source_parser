import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:source_parser/legado/flow/legado_flow_runner.dart';
import 'package:source_parser/legado/js/legado_js_cache.dart';
import 'package:source_parser/legado/js/legado_js_host.dart';
import 'package:source_parser/legado/js/legado_js_runner.dart';
import 'package:source_parser/legado/js/quickjs_js_runtime.dart';
import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/legado/net/analyze_url.dart';
import 'package:source_parser/legado/net/cookie_store.dart';
import 'package:source_parser/legado/net/legado_http_client.dart';
import 'package:source_parser/legado/rule/analyze_rule.dart';
import 'package:source_parser/legado/rule/expression_js_runtime.dart';
import 'package:source_parser/legado/rule/js_runtime.dart';
import 'package:source_parser/legado/state/legado_source_state_store.dart';
import 'package:source_parser/legado/webview/legado_web_view_runner.dart';
import 'package:source_parser/model/book_entity.dart';
import 'package:source_parser/model/chapter_entity.dart';
import 'package:source_parser/model/debug.dart';
import 'package:source_parser/model/explore.dart';
import 'package:source_parser/model/source_entity.dart';
import 'package:source_parser/schema/book.dart';
import 'package:source_parser/schema/source.dart';

/// 阅读3（Legado）书源执行引擎。
///
/// P0 阶段仅提供分发骨架与书源解析，具体的搜索、详情、目录、正文、发现
/// 执行逻辑将在后续阶段（规则引擎、请求层、JS 运行时、流程编排）中实现。
class LegadoSourceEngine {
  static final LegadoSourceEngine instance = LegadoSourceEngine._();

  /// 全局 Cookie 存储（可通过 [configureStorage] 替换为文件持久化实例）。
  LegadoCookieStore cookieStore = LegadoCookieStore();

  /// 书源状态存储（变量、登录 Header 与登录信息）。
  LegadoSourceStateStore sourceStateStore = LegadoSourceStateStore();

  LegadoHttpClient? _httpClient;

  /// WebView 执行器（由应用启动时注入）。
  LegadoWebViewRunner? _webViewRunner;

  /// 全局 JS `cache` 对象存储。
  final LegadoJsCache jsCache = LegadoJsCache();

  final Map<String, String> _resolvedJsLibScripts = {};

  final Map<String, String> _jsLibUrlCache = {};

  final Map<String, Map<String, Object?>> _sourceBindingCache = {};

  LegadoQuickJsRuntime? _defaultJsRuntime;

  LegadoJsHost? _jsHost;

  LegadoSourceEngine._();

  /// 默认 JS 运行时（QuickJS；原生库不可用时回退到表达式求值器）。
  LegadoQuickJsRuntime get defaultJsRuntime =>
      _defaultJsRuntime ??= _createDefaultRuntime();

  /// 默认 HTTP 客户端。
  LegadoHttpClient get httpClient => _httpClient ??= LegadoHttpClient(
        cookieStore: cookieStore,
        webViewRunner: _webViewRunner,
      );

  /// 覆盖默认 HTTP 客户端（测试可注入离线回放客户端）。
  set httpClient(LegadoHttpClient? client) {
    _httpClient = client;
  }

  LegadoJsHost get jsHost => _jsHost ??= LegadoJsHost(
        cookieStore: cookieStore,
        cache: jsCache,
        onSourceChanged: _onSourceChanged,
      );

  /// 应用层交互式验证码回调（`java.getVerificationCode`）。
  LegadoVerificationCodeHandler? verificationCodeHandler;

  /// 应用层 UI 动作回调（搜索、打开浏览器、刷新页面等）。
  LegadoJsUiActionHandler? get uiHandler => jsHost.uiHandler;

  set uiHandler(LegadoJsUiActionHandler? value) {
    jsHost.uiHandler = value;
  }

  LegadoWebViewRunner? get webViewRunner => _webViewRunner;

  set webViewRunner(LegadoWebViewRunner? value) {
    _webViewRunner = value;
    _httpClient = null;
  }

  /// 根据 Legado 书源与 URL 规则构造请求（解析选项、编码、JS、headers）。
  AnalyzeUrl buildRequest(
    LegadoBookSource source,
    String urlRule, {
    String baseUrl = '',
    String? key,
    int? page,
    LegadoJsRuntime? jsRuntime,
    Map<String, Object?> jsBindings = const {},
    Map<String, String> extraParams = const {},
  }) {
    return AnalyzeUrl(
      urlRule,
      key: key,
      page: page,
      baseUrl: baseUrl,
      header: headerFor(source),
      enabledCookieJar: source.enabledCookieJar,
      sourceKey: source.bookSourceUrl,
      jsRuntime: jsRuntime ?? defaultJsRuntime,
      jsBindings: {
        'source': sourceBindingsFor(source),
        ...jsBindings,
      },
      extraParams: extraParams,
      jsLib: jsLibFor(source),
    );
  }

  AnalyzeUrl buildRequestForSource(
    Source source,
    String urlRule, {
    String baseUrl = '',
    String? key,
    int? page,
    LegadoJsRuntime? jsRuntime,
    Map<String, Object?> jsBindings = const {},
    Map<String, String> extraParams = const {},
  }) {
    return buildRequest(
      parse(source),
      urlRule,
      baseUrl: baseUrl,
      key: key,
      page: page,
      jsRuntime: jsRuntime,
      jsBindings: jsBindings,
      extraParams: extraParams,
    );
  }

  /// 应用侧配置：注入 WebView 实现以及可选刷新 HTTP 客户端。
  void configure({LegadoWebViewRunner? webViewRunner}) {
    if (webViewRunner != null) {
      _webViewRunner = webViewRunner;
    }
    _httpClient = null;
  }

  /// 使用目录下的文件持久化 Cookie 与书源状态。
  void configureStorage(Directory directory) {
    cookieStore = LegadoCookieStore(
      storageFile: File(p.join(directory.path, 'legado_cookies.json')),
    );
    sourceStateStore = LegadoSourceStateStore(
      storageFile: File(p.join(directory.path, 'legado_source_state.json')),
    );
    _httpClient = null;
    _defaultJsRuntime?.dispose();
    _defaultJsRuntime = null;
    _jsHost = null;
  }

  /// 创建规则解析器，供后续阶段的流程编排（搜索/详情/目录/正文）使用。
  AnalyzeRule createAnalyzeRule({
    required Object? content,
    String baseUrl = '',
    LegadoVariableStore? variables,
    LegadoJsRuntime? jsRuntime,
    Map<String, Object?> jsBindings = const {},
    Map<String, String> context = const {},
    LegadoBookSource? source,
  }) {
    return AnalyzeRule(
      content: content,
      baseUrl: baseUrl,
      variables: variables,
      jsRuntime: jsRuntime ?? defaultJsRuntime,
      jsBindings: {
        if (source != null) 'source': sourceBindingsFor(source),
        ...jsBindings,
      },
      context: context,
      jsLib: source == null ? '' : jsLibFor(source),
    );
  }

  /// 书源调试：依次执行搜索、详情、目录、正文并产出各阶段结果。
  Stream<DebugResultEntity> debug(
    SourceEntity sourceEntity, {
    String credential = '都市',
  }) async* {
    final source = parseEntity(sourceEntity);
    final runner = LegadoFlowRunner(
      engine: this,
      source: source,
      sourceId: sourceEntity.id,
    );
    final trace = LegadoFlowTrace();

    List<Book> books;
    try {
      books = await runner.search(credential, trace: trace);
      yield DebugResultEntity(
        title: '搜索',
        html: trace.searchHtml,
        json: jsonEncode(books.map(_debugBookJson).toList()),
        length: trace.searchHtml.length,
      );
    } catch (error, stackTrace) {
      final html =
          trace.searchHtml.isEmpty ? error.toString() : trace.searchHtml;
      yield DebugResultEntity(
        title: '搜索',
        html: html,
        json: jsonEncode([
          {'error': error.toString(), 'stackTrace': stackTrace.toString()},
        ]),
        length: html.length,
      );
      return;
    }
    if (books.isEmpty) return;

    Book book;
    try {
      book = await runner.getBookInfo(books.first.url, trace: trace);
      yield DebugResultEntity(
        title: '详情',
        html: trace.informationHtml,
        json: jsonEncode(_debugBookJson(book)),
        length: trace.informationHtml.length,
      );
    } catch (error, stackTrace) {
      final html = trace.informationHtml.isEmpty
          ? error.toString()
          : trace.informationHtml;
      yield DebugResultEntity(
        title: '详情',
        html: html,
        json: jsonEncode({
          'error': error.toString(),
          'stackTrace': stackTrace.toString(),
        }),
        length: html.length,
      );
      return;
    }
    if (book.catalogueUrl.isEmpty) return;

    List<ChapterEntity> chapters;
    try {
      chapters = await runner.getChapters(
        book.catalogueUrl,
        bookUrl: book.url,
        trace: trace,
      );
      yield DebugResultEntity(
        title: '目录',
        html: trace.catalogueHtml,
        json: jsonEncode(chapters.map((chapter) => chapter.toJson()).toList()),
        length: trace.catalogueHtml.length,
      );
    } catch (error, stackTrace) {
      final html =
          trace.catalogueHtml.isEmpty ? error.toString() : trace.catalogueHtml;
      yield DebugResultEntity(
        title: '目录',
        html: html,
        json: jsonEncode([
          {'error': error.toString(), 'stackTrace': stackTrace.toString()},
        ]),
        length: html.length,
      );
      return;
    }
    if (chapters.isEmpty) return;

    try {
      final content = await runner.getContent(
        url: chapters.first.url,
        title: chapters.first.name,
        bookUrl: book.url,
        trace: trace,
      );
      yield DebugResultEntity(
        title: '正文',
        html: trace.contentHtml,
        json: jsonEncode({'content': content}),
        length: trace.contentHtml.length,
      );
    } catch (error, stackTrace) {
      final html =
          trace.contentHtml.isEmpty ? error.toString() : trace.contentHtml;
      yield DebugResultEntity(
        title: '正文',
        html: html,
        json: jsonEncode({
          'error': error.toString(),
          'stackTrace': stackTrace.toString(),
        }),
        length: html.length,
      );
    }
  }

  /// 使用默认（或指定）JS 运行时异步执行脚本，自动完成 `java.ajax` 等
  /// 网络请求的中断-重放。
  Future<Object?> evaluateJs(
    String script, {
    Map<String, Object?> bindings = const {},
    LegadoJsRuntime? jsRuntime,
  }) async {
    final runtime = jsRuntime ?? defaultJsRuntime;
    await _ensureJsLibForBindings(runtime, bindings);
    if (runtime is LegadoAsyncJsRuntime) {
      return runtime.evaluateAsync(script, bindings);
    }
    return runtime.evaluate(script, bindings);
  }

  /// 发送书源请求，返回解码后的响应。
  Future<LegadoResponse> fetch(
    LegadoBookSource source,
    String urlRule, {
    String baseUrl = '',
    String? key,
    int? page,
    LegadoJsRuntime? jsRuntime,
    Map<String, Object?> jsBindings = const {},
    Map<String, String> extraParams = const {},
    bool useCache = false,
    bool reacquire = false,
    LegadoHttpClient? client,
  }) async {
    final analyzeUrl = buildRequest(
      source,
      urlRule,
      baseUrl: baseUrl,
      key: key,
      page: page,
      jsRuntime: jsRuntime,
      jsBindings: jsBindings,
      extraParams: extraParams,
    );
    final response = await (client ?? httpClient).request(
      analyzeUrl,
      useCache: useCache,
      reacquire: reacquire,
    );
    return applyLoginCheckJs(
      source,
      response,
      requestUrl: analyzeUrl.requestUrl,
      requestMethod:
          (analyzeUrl.customMethod ?? analyzeUrl.method.name).toUpperCase(),
      bindings: {
        ...jsBindings,
        if (key != null) 'key': key,
        if (page != null) 'page': page,
        'baseUrl': baseUrl,
      },
    );
  }

  /// 执行书源的 `loginCheckJs`，按返回值替换或保留响应。
  ///
  /// 返回 `null` 时保留原响应；返回字符串时替换响应体；返回
  /// `StrResponse`（或原 `result` 对象）时替换 URL、状态码、响应头与 body。
  /// 脚本抛出的异常会向上传播，用于终止一次失效的请求流程。
  Future<LegadoResponse> applyLoginCheckJs(
    LegadoBookSource source,
    LegadoResponse response, {
    Map<String, Object?> bindings = const {},
    String? requestUrl,
    String? requestMethod,
  }) async {
    final script = source.loginCheckJs.trim();
    if (script.isEmpty) return response;
    final headers = <String, Object?>{};
    response.headers.forEach((key, values) {
      headers[key] = List<String>.from(values);
    });
    final responseData = <String, Object?>{
      '__legado_response__': true,
      'url': response.url,
      'statusCode': response.statusCode,
      'code': response.statusCode,
      'message': '',
      'body': response.body,
      'headers': headers,
      'callTimeMs': response.callTimeMs,
      'cookies': <String, Object?>{},
      'requestUrl': requestUrl ?? response.url,
      'requestMethod': requestMethod ?? 'GET',
    };
    final result = await evaluateJs(
      script,
      bindings: {
        ...bindings,
        'source': bindings['source'] ?? sourceBindingsFor(source),
        'result': responseData,
        'baseUrl': bindings['baseUrl'] ?? (requestUrl ?? response.url),
      },
    );
    if (result == null) return response;
    if (result is String) {
      return LegadoResponse(
        url: response.url,
        statusCode: response.statusCode,
        body: result,
        headers: response.headers,
        callTimeMs: response.callTimeMs,
        charset: response.charset,
      );
    }
    if (result is Map) {
      final rawData = result['__legado_response_data__'];
      if (rawData is Map) {
        return _responseFromLoginCheckData(rawData, fallback: response);
      }
    }
    return response;
  }

  Stream<ChapterEntity> getChapters(Source source, String url) async* {
    final chapters = await _flowRunner(source).getChapters(url);
    for (final chapter in chapters) {
      yield chapter;
    }
  }

  Future<String> getContent(
    Source source, {
    required String url,
    required String title,
    bool reacquire = false,
  }) {
    return _flowRunner(source).getContent(url: url, title: title);
  }

  Future<List<ExploreResult>> getExplore(Source source, {int page = 1}) {
    return _flowRunner(source).explore(page: page);
  }

  Future<Book> getInformation(Source source, String url) {
    return _flowRunner(source).getBookInfo(url);
  }

  /// 计算书源实际请求头：书源 header 叠加登录 Header（登录 Header 优先）。
  String headerFor(LegadoBookSource source) {
    final bindings = sourceBindingsFor(source);
    final loginHeaderRaw = bindings['loginHeader']?.toString() ?? '';
    if (loginHeaderRaw.trim().isEmpty) return source.header;
    final merged = <String, String>{};
    void merge(String raw) {
      final text = raw.trim();
      if (text.isEmpty) return;
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            if (value != null) merged[key.toString()] = value.toString();
          });
        }
      } catch (_) {
        // 非法 JSON 的 header 忽略。
      }
    }

    merge(source.header);
    merge(loginHeaderRaw);
    return jsonEncode(merged);
  }

  /// 同步获取已解析（或直接文本）的 jsLib 文本，供同步构造解析器使用。
  String jsLibFor(LegadoBookSource source) {
    final raw = source.jsLib.trim();
    if (raw.isEmpty) return '';
    final cached = _resolvedJsLibScripts['${source.bookSourceUrl}\n$raw'];
    if (cached != null) return cached;
    if (!raw.startsWith('{')) return raw;
    return '';
  }

  /// 从 `rawSource` 解析出 Legado 书源定义。
  LegadoBookSource parse(Source source) {
    if (source.rawSource.isEmpty) {
      throw StateError('Legado 书源缺少原始书源数据：${source.name}');
    }
    final json = jsonDecode(source.rawSource);
    if (json is! Map) {
      throw const FormatException('Legado 书源原始数据不是 JSON 对象');
    }
    return LegadoBookSource.fromJson(Map<String, dynamic>.from(json));
  }

  LegadoBookSource parseEntity(SourceEntity source) {
    if (source.rawSource.isEmpty) {
      throw StateError('Legado 书源缺少原始书源数据：${source.name}');
    }
    final json = jsonDecode(source.rawSource);
    if (json is! Map) {
      throw const FormatException('Legado 书源原始数据不是 JSON 对象');
    }
    return LegadoBookSource.fromJson(Map<String, dynamic>.from(json));
  }

  /// 把书源绑定中的变量与登录信息写回 [sourceStateStore]。
  void persistSourceState(LegadoBookSource source) {
    _onSourceChanged(sourceBindingsFor(source));
  }

  /// 解析并缓存书源 `jsLib`：支持直接 JS 文本，或 `{"name":"url"}` 形式的远程脚本。
  Future<String> prepareJsLib(LegadoBookSource source) async {
    final raw = source.jsLib.trim();
    if (raw.isEmpty) return '';
    return _resolveJsLib(
      raw,
      sourceKey: source.bookSourceUrl,
      header: headerFor(source),
      enabledCookieJar: source.enabledCookieJar,
    );
  }

  /// 在 [action] 执行过程中遇到 [LegadoJsSuspendException] 时，解析缺失的
  /// 网络请求并重放整个操作（供 P4 规则流程编排使用）。
  Future<T> runWithJsReplay<T>(
    T Function() action, {
    LegadoJsRuntime? jsRuntime,
  }) {
    final runtime = jsRuntime ?? defaultJsRuntime;
    if (runtime is LegadoAsyncJsRuntime) {
      return runtime.runWithReplay(action);
    }
    return Future.value(action());
  }

  Future<List<Book>> search(
    Source source,
    String credential, {
    int page = 1,
  }) {
    return _flowRunner(source).search(credential, page: page);
  }

  /// 获取书源在 JS 中的 `source` 绑定对象（按书源 URL 复用，保留书源变量与登录信息）。
  Map<String, Object?> sourceBindingsFor(LegadoBookSource source) {
    final key = source.bookSourceUrl;
    final fresh = <String, Object?>{...source.toJson()};
    final cached = _sourceBindingCache[key];
    if (cached != null) {
      final variable = cached['variable'];
      final loginHeader = cached['loginHeader'];
      final loginInfo = cached['loginInfo'];
      cached.addAll(fresh);
      if (variable != null) {
        cached['variable'] = variable;
      }
      if (loginHeader != null) cached['loginHeader'] = loginHeader;
      if (loginInfo != null) cached['loginInfo'] = loginInfo;
      cached.putIfAbsent('variable', () => '');
      return cached;
    }
    fresh['key'] = key;
    final saved = sourceStateStore.get(key);
    fresh.putIfAbsent('variable', () => saved.variable);
    if (saved.loginHeader.isNotEmpty) {
      fresh['loginHeader'] = saved.loginHeader;
    }
    if (saved.loginInfo.isNotEmpty) {
      fresh['loginInfo'] = saved.loginInfo;
    }
    _sourceBindingCache[key] = fresh;
    return fresh;
  }

  LegadoResponse _responseFromLoginCheckData(
    Map rawData, {
    required LegadoResponse fallback,
  }) {
    final data = <String, Object?>{};
    rawData.forEach((key, value) {
      data[key.toString()] = value;
    });
    final rawUrl = data['url']?.toString() ?? '';
    final url = rawUrl.isEmpty ? fallback.url : rawUrl;
    final rawStatus = data['statusCode'] ?? data['code'];
    final statusCode = rawStatus is num
        ? rawStatus.toInt()
        : int.tryParse(rawStatus?.toString() ?? '') ?? fallback.statusCode;
    final rawBody = data['body'];
    final body = rawBody == null ? fallback.body : rawBody.toString();
    final Map<String, List<String>> headers;
    if (data.containsKey('headers')) {
      headers = _normalizeLoginCheckHeaders(data['headers']);
    } else {
      headers = fallback.headers;
    }
    final callTimeMs = data['callTimeMs'] is num
        ? (data['callTimeMs'] as num).toInt()
        : fallback.callTimeMs;
    final sameBody = body == fallback.body;
    return LegadoResponse(
      url: url,
      statusCode: statusCode == 0 ? fallback.statusCode : statusCode,
      body: body,
      headers: headers,
      callTimeMs: callTimeMs,
      bytes: sameBody ? fallback.bytes : null,
      charset: sameBody ? fallback.charset : null,
    );
  }

  static Map<String, List<String>> _normalizeLoginCheckHeaders(Object? raw) {
    final result = <String, List<String>>{};
    if (raw is Map) {
      raw.forEach((key, value) {
        if (value is List) {
          result[key.toString()] =
              value.map((item) => item.toString()).toList();
        } else if (value != null) {
          result[key.toString()] = [value.toString()];
        }
      });
    }
    return result;
  }

  LegadoQuickJsRuntime _createDefaultRuntime() {
    final runtime = LegadoQuickJsRuntime(
      host: jsHost,
      resolver: _resolveJsRequest,
      fallback: const LegadoExpressionJsRuntime(),
    );
    return runtime;
  }

  Future<void> _ensureJsLibForBindings(
    LegadoJsRuntime runtime,
    Map<String, Object?> bindings,
  ) async {
    if (runtime is! LegadoJsLibraryBindable) return;
    final sourceData = bindings['source'];
    if (sourceData is! Map) return;
    final raw = sourceData['jsLib']?.toString().trim() ?? '';
    if (raw.isEmpty) return;
    final script = await _resolveJsLib(
      raw,
      sourceKey: sourceData['bookSourceUrl']?.toString() ?? '',
      header: sourceData['header']?.toString() ?? '',
      enabledCookieJar: sourceData['enabledCookieJar'] is bool
          ? sourceData['enabledCookieJar'] as bool
          : true,
    );
    if (script.trim().isNotEmpty) {
      (runtime as LegadoJsLibraryBindable).ensureJsLibrary(script, {
        'source': sourceData,
      });
    }
  }

  LegadoFlowRunner _flowRunner(Source source) {
    return LegadoFlowRunner(
      engine: this,
      source: parse(source),
      sourceId: source.id,
    );
  }

  void _onSourceChanged(Map<String, Object?> data) {
    final key = data['bookSourceUrl']?.toString() ?? '';
    if (key.isEmpty) return;
    sourceStateStore.save(
      key,
      LegadoSourceState(
        variable: data['variable']?.toString() ?? '',
        loginHeader: data['loginHeader']?.toString() ?? '',
        loginInfo: data['loginInfo']?.toString() ?? '',
      ),
    );
  }

  Future<String> _resolveJsLib(
    String raw, {
    required String sourceKey,
    required String header,
    required bool enabledCookieJar,
  }) async {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final key = '$sourceKey\n$trimmed';
    final cached = _resolvedJsLibScripts[key];
    if (cached != null) return cached;
    if (!trimmed.startsWith('{')) {
      _resolvedJsLibScripts[key] = trimmed;
      return trimmed;
    }
    Map<String, dynamic>? libMap;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map) {
        libMap = Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      libMap = null;
    }
    if (libMap == null) {
      _resolvedJsLibScripts[key] = trimmed;
      return trimmed;
    }
    final parts = <String>[];
    for (final value in libMap.values) {
      final text = value?.toString().trim() ?? '';
      if (text.isEmpty) continue;
      final lower = text.toLowerCase();
      if (lower.startsWith('http://') || lower.startsWith('https://')) {
        var script = _jsLibUrlCache[text];
        if (script == null) {
          final analyzeUrl = AnalyzeUrl(
            text,
            baseUrl: sourceKey,
            header: header,
            enabledCookieJar: enabledCookieJar,
            sourceKey: sourceKey,
            jsRuntime: defaultJsRuntime,
          );
          final response = await httpClient.request(analyzeUrl);
          script = response.body;
          _jsLibUrlCache[text] = script;
        }
        if (script.isNotEmpty) parts.add(script);
      } else {
        parts.add(text);
      }
    }
    final result = parts.join('\n');
    _resolvedJsLibScripts[key] = result;
    return result;
  }

  Future<Map<String, Object?>> _resolveJsRequest(
    LegadoJsPendingRequest request,
    LegadoJsHost host,
  ) {
    final resolver = LegadoJsNetworkResolver(
      httpClient: httpClient,
      jsRuntime: defaultJsRuntime,
      webViewRunner: _webViewRunner,
      verificationCodeHandler: verificationCodeHandler,
    );
    return resolver.resolve(request, host);
  }

  static Map<String, dynamic> _debugBookJson(Book book) {
    final entity = BookEntity()
      ..id = book.id
      ..author = book.author
      ..archive = book.archive
      ..catalogueUrl = book.catalogueUrl
      ..category = book.category
      ..cover = book.cover
      ..introduction = book.introduction
      ..latestChapter = book.latestChapter
      ..name = book.name
      ..status = book.status
      ..updatedAt = book.updatedAt
      ..url = book.url
      ..words = book.words
      ..sourceId = book.sourceId;
    return entity.toJson();
  }
}
