import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:source_parser/legado/flow/legado_flow_runner.dart';
import 'package:source_parser/legado/flow/legado_image.dart';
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

  final Map<String, LegadoBookSource> _coverDecoders = {};

  final Map<String, Uint8List> _coverBytesCache = {};

  final Map<String, Uint8List> _chapterImageCache = {};

  final Map<String, Future<Uint8List>> _chapterImageInflight = {};

  static const int _maxCoverDecoders = 512;

  static const int _maxCoverBytesCache = 64;

  static const int _maxChapterImageCache = 32;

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
      concurrentRate: source.concurrentRate,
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
    resetCoverState();
    clearChapterImageCache();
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

  /// 未指定校验关键字时书源调试使用的默认搜索词。
  static const defaultDebugCredential = '都市';

  /// 书源调试：依次执行搜索、详情、目录、正文并产出各阶段结果。
  ///
  /// 搜索词：[credential] 显式传入时优先使用；未传入时取书源
  /// `ruleSearch.checkKeyWord`（见 [LegadoBookSource.getCheckKeyword]），
  /// 未配置或无效时回退到 [defaultDebugCredential]。
  Stream<DebugResultEntity> debug(
    SourceEntity sourceEntity, {
    String? credential,
  }) async* {
    final source = parseEntity(sourceEntity);
    final keyword =
        credential ?? source.getCheckKeyword(defaultDebugCredential);
    final runner = LegadoFlowRunner(
      engine: this,
      source: source,
      sourceId: sourceEntity.id,
    );
    final trace = LegadoFlowTrace();

    List<Book> books;
    try {
      books = await runner.search(keyword, trace: trace);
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

  Stream<ChapterEntity> getChapters(
    Source source,
    String url, {
    String? bookUrl,
  }) async* {
    final chapters = await _flowRunner(source).getChapters(
      url,
      bookUrl: bookUrl,
    );
    for (final chapter in chapters) {
      yield chapter;
    }
  }

  Future<String> getContent(
    Source source, {
    required String url,
    required String title,
    String? bookUrl,
    bool reacquire = false,
  }) {
    return _flowRunner(source).getContent(
      url: url,
      title: title,
      bookUrl: bookUrl,
    );
  }

  /// 获取正文及正文页解析出的标题（`ruleContent.title`）。
  Future<LegadoContentResult> getContentResult(
    Source source, {
    required String url,
    required String title,
    String? bookUrl,
  }) {
    return _flowRunner(source).getContentResult(
      url: url,
      title: title,
      bookUrl: bookUrl,
    );
  }

  /// 解析图片/漫画书源的章节图片列表。
  Future<List<LegadoImageEntry>> getChapterImages(
    Source source, {
    required String url,
    required String title,
    String? bookUrl,
  }) {
    return _flowRunner(source).getChapterImages(
      url: url,
      title: title,
      bookUrl: bookUrl,
    );
  }

  /// 使用已解析的书源解析图片章节，避免重复 JSON 解析。
  Future<List<LegadoImageEntry>> getChapterImagesFromSource(
    LegadoBookSource source, {
    required String url,
    required String title,
    String? bookUrl,
  }) {
    return LegadoFlowRunner(
      engine: this,
      source: source,
    ).getChapterImages(url: url, title: title, bookUrl: bookUrl);
  }

  Future<List<ExploreResult>> getExplore(
    Source source, {
    int page = 1,
    bool onlyPaging = false,
  }) {
    return _flowRunner(source).explore(page: page, onlyPaging: onlyPaging);
  }

  /// 加载发现页指定分类的某一页书籍。
  Future<List<Book>> getExploreCategory(
    Source source,
    String key, {
    int page = 1,
  }) {
    return _flowRunner(source).exploreCategory(key, page: page);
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
      concurrentRate: source.concurrentRate,
    );
  }

  /// 登记封面 URL 与携带 `coverDecodeJs` 的书源，供 [loadCoverBytes] 解密封面。
  void registerCoverSource(String coverUrl, LegadoBookSource source) {
    final url = coverUrl.trim();
    if (url.isEmpty || source.coverDecodeJs.trim().isEmpty) return;
    _coverDecoders.remove(url);
    _coverDecoders[url] = source;
    while (_coverDecoders.length > _maxCoverDecoders) {
      _coverDecoders.remove(_coverDecoders.keys.first);
    }
  }

  /// 指定封面地址是否存在可用的解密脚本。
  bool hasCoverDecoder(String coverUrl) =>
      _coverDecoders.containsKey(coverUrl.trim());

  /// 取得已登记的封面解密书源。
  LegadoBookSource? coverSourceFor(String coverUrl) =>
      _coverDecoders[coverUrl.trim()];

  /// 清空已缓存的解密封面字节。
  void clearCoverCache() => _coverBytesCache.clear();

  /// 清空封面解密登记和字节缓存。
  void resetCoverState() {
    _coverDecoders.clear();
    _coverBytesCache.clear();
  }

  /// 下载封面并在书源配置了 `coverDecodeJs` 时执行解密。
  ///
  /// 返回 `null` 表示该地址未登记解密书源或下载失败；解密结果为空时回退为原始
  /// 下载字节。成功结果会按 URL 缓存，`reacquire: true` 可强制重新下载。
  Future<Uint8List?> loadCoverBytes(
    String coverUrl, {
    bool reacquire = false,
    LegadoJsRuntime? jsRuntime,
    LegadoHttpClient? client,
  }) async {
    final url = coverUrl.trim();
    if (url.isEmpty) return null;
    if (!reacquire) {
      final cached = _coverBytesCache[url];
      if (cached != null) return cached;
    }
    final source = _coverDecoders[url];
    if (source == null) return null;
    try {
      final bytes = await fetchCoverBytes(
        source,
        url,
        jsRuntime: jsRuntime,
        client: client,
        reacquire: reacquire,
      );
      if (bytes == null || bytes.isEmpty) {
        return reacquire ? _coverBytesCache[url] : null;
      }
      _coverBytesCache.remove(url);
      _coverBytesCache[url] = bytes;
      while (_coverBytesCache.length > _maxCoverBytesCache) {
        _coverBytesCache.remove(_coverBytesCache.keys.first);
      }
      return bytes;
    } catch (_) {
      return _coverBytesCache[url];
    }
  }

  /// 使用指定书源下载并执行 `coverDecodeJs`，不从全局登记表缓存读取。
  Future<Uint8List?> fetchCoverBytes(
    LegadoBookSource source,
    String coverUrl, {
    LegadoJsRuntime? jsRuntime,
    LegadoHttpClient? client,
    bool reacquire = false,
  }) async {
    final url = coverUrl.trim();
    if (url.isEmpty) return null;
    final runtime = jsRuntime ?? defaultJsRuntime;
    final analyzeUrl = buildRequest(
      source,
      url,
      baseUrl: source.bookSourceUrl,
      jsRuntime: runtime,
    );
    final response = await (client ?? httpClient).request(
      analyzeUrl,
      reacquire: reacquire,
    );
    final rawBytes = response.bytes != null
        ? Uint8List.fromList(response.bytes!)
        : Uint8List.fromList(utf8.encode(response.body));
    if (!response.isSuccessful && rawBytes.isEmpty) return null;
    final script = source.coverDecodeJs.trim();
    if (script.isEmpty) return rawBytes;
    if (rawBytes.isEmpty) return null;
    final decoded = await evaluateJs(
      script,
      jsRuntime: runtime,
      bindings: {
        'source': sourceBindingsFor(source),
        'baseUrl': url,
        'src': url,
        'result': <String, Object?>{
          '__legado_input_stream__': true,
          'bytes': rawBytes.toList(growable: false),
        },
      },
    );
    final bytes = _bytesFromCoverResult(decoded);
    if (bytes != null && bytes.isNotEmpty) return bytes;
    final encoded = _decodeCoverString(decoded);
    if (encoded != null && encoded.isNotEmpty) return encoded;
    return rawBytes;
  }

  /// 使用书源 `ruleContent.imageDecode` 解码漫画/图片正文的原始字节。
  ///
  /// 脚本绑定 `result`（原始图片字节数组）、`src`（图片地址）与 `source`。
  /// 未配置脚本或脚本返回空值时保留原始字节。
  Future<Uint8List> decodeContentImage(
    LegadoBookSource source,
    String src,
    List<int> bytes, {
    LegadoJsRuntime? jsRuntime,
  }) async {
    final original = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    final script = source.ruleContent.imageDecode.trim();
    if (script.isEmpty || original.isEmpty) return original;
    try {
      final decoded = await evaluateJs(
        script,
        jsRuntime: jsRuntime,
        bindings: {
          'source': sourceBindingsFor(source),
          'src': src,
          'baseUrl': src,
          'result': original.toList(growable: false),
        },
      );
      final out = _bytesFromCoverResult(decoded);
      if (out != null && out.isNotEmpty) return out;
    } catch (_) {
      // 脚本失败时退回原图，避免中断正文加载。
    }
    return original;
  }

  /// 清空漫画/图片章节的内存字节缓存。
  void clearChapterImageCache() {
    _chapterImageCache.clear();
    _chapterImageInflight.clear();
  }

  /// 下载章节图片并执行 `ruleContent.imageDecode` 解码。
  ///
  /// [url] 为图片完整请求地址（可携带 `,{...}` JSON 请求选项，例如
  /// Referer/headers）；[src] 为解码脚本中使用的原始图片地址，缺省时从
  /// [url] 中剥离请求选项。相同书源与地址的成功结果会做有界内存缓存。
  Future<Uint8List> loadContentImage(
    LegadoBookSource source,
    String url, {
    String? src,
    String baseUrl = '',
    bool reacquire = false,
    LegadoHttpClient? client,
    LegadoJsRuntime? jsRuntime,
  }) async {
    final trimmedUrl = url.trim();
    if (trimmedUrl.isEmpty) {
      throw StateError('图片地址为空');
    }
    final srcUrl = (src == null || src.trim().isEmpty)
        ? _stripImageUrlOptions(trimmedUrl)
        : src.trim();
    final cacheKey = '${source.bookSourceUrl}\n$trimmedUrl';
    if (!reacquire) {
      final cached = _chapterImageCache[cacheKey];
      if (cached != null) return cached;
      final pending = _chapterImageInflight[cacheKey];
      if (pending != null) return pending;
    }
    final runtime = jsRuntime ?? defaultJsRuntime;
    final future = _fetchContentImageBytes(
      source,
      trimmedUrl,
      srcUrl: srcUrl,
      baseUrl: baseUrl,
      reacquire: reacquire,
      client: client,
      runtime: runtime,
    );
    _chapterImageInflight[cacheKey] = future;
    try {
      final bytes = await future;
      if (bytes.isNotEmpty) {
        _chapterImageCache.remove(cacheKey);
        _chapterImageCache[cacheKey] = bytes;
        while (_chapterImageCache.length > _maxChapterImageCache) {
          _chapterImageCache.remove(_chapterImageCache.keys.first);
        }
      }
      return bytes;
    } finally {
      if (identical(_chapterImageInflight[cacheKey], future)) {
        _chapterImageInflight.remove(cacheKey);
      }
    }
  }

  Future<Uint8List> _fetchContentImageBytes(
    LegadoBookSource source,
    String requestUrl, {
    required String srcUrl,
    required String baseUrl,
    required bool reacquire,
    required LegadoHttpClient? client,
    required LegadoJsRuntime runtime,
  }) async {
    final dataUriBytes =
        _decodeDataUriImage(srcUrl) ?? _decodeDataUriImage(requestUrl);
    if (dataUriBytes != null) {
      return decodeContentImage(
        source,
        srcUrl,
        dataUriBytes,
        jsRuntime: runtime,
      );
    }
    final analyzeUrl = buildRequest(
      source,
      requestUrl,
      baseUrl: baseUrl.isEmpty ? source.bookSourceUrl : baseUrl,
      jsRuntime: runtime,
      jsBindings: {'src': srcUrl},
    );
    final response = await (client ?? httpClient).request(
      analyzeUrl,
      reacquire: reacquire,
    );
    final rawBytes = response.bytes != null
        ? Uint8List.fromList(response.bytes!)
        : Uint8List.fromList(utf8.encode(response.body));
    if (!response.isSuccessful || rawBytes.isEmpty) {
      throw StateError(
        '图片加载失败(${response.statusCode}): $srcUrl',
      );
    }
    return decodeContentImage(
      source,
      srcUrl,
      rawBytes,
      jsRuntime: runtime,
    );
  }

  static String _stripImageUrlOptions(String url) {
    final match = RegExp(r'\s*,\s*(?=\{)').firstMatch(url);
    return match == null ? url : url.substring(0, match.start);
  }

  static Uint8List? _decodeDataUriImage(String value) {
    final text = value.trim();
    if (!text.toLowerCase().startsWith('data:')) return null;
    final comma = text.indexOf(',');
    if (comma < 0) return null;
    final header = text.substring(0, comma).toLowerCase();
    if (!header.contains('base64')) return null;
    try {
      return base64Decode(base64.normalize(text.substring(comma + 1)));
    } catch (_) {
      return null;
    }
  }

  /// 触发书源 `ruleContent.callBackJs` 事件回调，返回脚本原始结果。
  ///
  /// 事件例如 `addBookShelf`、`delBookShelf`、`clickCustomButton`、
  /// `clickBookName`、`clickAuthor`、`clickBookLabel` 等；脚本可使用
  /// `event`、`book`、`chapter`、`source`、`result` 与 `jsLib`。
  Future<Object?> runCallbackEvent(
    LegadoBookSource source,
    String event, {
    Map<String, Object?>? book,
    Map<String, Object?>? chapter,
    Object? result,
    String baseUrl = '',
    Map<String, Object?> extraBindings = const {},
    LegadoJsRuntime? jsRuntime,
  }) async {
    final script = source.ruleContent.callBackJs.trim();
    if (script.isEmpty) return null;
    await prepareJsLib(source);
    final runtime = jsRuntime ?? defaultJsRuntime;
    final bookMap = _normalizeCallbackBook(source, book);
    final chapterMap = _normalizeCallbackChapter(
      chapter,
      baseUrl: baseUrl.isEmpty
          ? (bookMap['bookUrl']?.toString() ?? source.bookSourceUrl)
          : baseUrl,
      bookUrl: bookMap['bookUrl']?.toString() ?? '',
    );
    return evaluateJs(
      script,
      jsRuntime: runtime,
      bindings: <String, Object?>{
        ...extraBindings,
        'source': sourceBindingsFor(source),
        'book': bookMap,
        'chapter': chapterMap,
        'event': event,
        'result': result ?? '',
        'baseUrl': baseUrl,
      },
    );
  }

  /// 触发事件回调并将返回值转换为布尔值（脚本返回 `true` 或非假值时为 true）。
  Future<bool> dispatchCallbackEvent(
    LegadoBookSource source,
    String event, {
    Map<String, Object?>? book,
    Map<String, Object?>? chapter,
    Object? result,
    String baseUrl = '',
    Map<String, Object?> extraBindings = const {},
    LegadoJsRuntime? jsRuntime,
  }) async {
    final value = await runCallbackEvent(
      source,
      event,
      book: book,
      chapter: chapter,
      result: result,
      baseUrl: baseUrl,
      extraBindings: extraBindings,
      jsRuntime: jsRuntime,
    );
    return _scriptResultIsTrue(value);
  }

  /// 执行书源 `ruleContent.payAction`，返回脚本原始结果。
  ///
  /// 脚本可使用 `baseUrl`、`book`、`chapter`、`source` 与 `result` 变量，
  /// 通常通过 `java.ajax` 等接口完成购买并返回布尔值。
  Future<Object?> runPayAction(
    LegadoBookSource source, {
    String baseUrl = '',
    Map<String, Object?>? book,
    Map<String, Object?>? chapter,
    Object? result,
    Map<String, Object?> extraBindings = const {},
    LegadoJsRuntime? jsRuntime,
  }) async {
    final script = source.ruleContent.payAction.trim();
    if (script.isEmpty) return null;
    await prepareJsLib(source);
    final runtime = jsRuntime ?? defaultJsRuntime;
    final bookMap = _normalizeCallbackBook(source, book);
    final chapterMap = _normalizeCallbackChapter(
      chapter,
      baseUrl: baseUrl.isEmpty
          ? (bookMap['bookUrl']?.toString() ?? source.bookSourceUrl)
          : baseUrl,
      bookUrl: bookMap['bookUrl']?.toString() ?? '',
    );
    return evaluateJs(
      script,
      jsRuntime: runtime,
      bindings: <String, Object?>{
        ...extraBindings,
        'source': sourceBindingsFor(source),
        'book': bookMap,
        'chapter': chapterMap,
        'baseUrl': baseUrl,
        'result': result ?? '',
      },
    );
  }

  /// 执行 `payAction` 并返回是否购买成功。
  Future<bool> payChapter(
    LegadoBookSource source, {
    String baseUrl = '',
    Map<String, Object?>? book,
    Map<String, Object?>? chapter,
    Object? result,
    Map<String, Object?> extraBindings = const {},
    LegadoJsRuntime? jsRuntime,
  }) async {
    final value = await runPayAction(
      source,
      baseUrl: baseUrl,
      book: book,
      chapter: chapter,
      result: result,
      extraBindings: extraBindings,
      jsRuntime: jsRuntime,
    );
    return _scriptResultIsTrue(value);
  }

  static Map<String, Object?> _normalizeCallbackBook(
    LegadoBookSource source,
    Map<String, Object?>? input,
  ) {
    final map = <String, Object?>{
      'bookUrl': '',
      'url': '',
      'tocUrl': '',
      'origin': source.bookSourceUrl,
      'originName': source.bookSourceName,
      'originOrder': source.customOrder,
      'type': source.bookSourceType,
      'name': '',
      'author': '',
      'kind': '',
      'customTag': '',
      'coverUrl': '',
      'customCoverUrl': '',
      'persistedCoverUrl': '',
      'intro': '',
      'customIntro': '',
      'charset': '',
      'group': 0,
      'latestChapterTitle': '',
      'latestChapterTime': 0,
      'lastCheckTime': 0,
      'lastCheckCount': 0,
      'totalChapterNum': 0,
      'durChapterTitle': '',
      'durChapterIndex': 0,
      'durChapterPos': 0,
      'durChapterTime': 0,
      'canUpdate': true,
      'order': 0,
      'wordCount': '',
      'variable': '',
      'readConfig': <String, Object?>{
        'useReplaceRule': false,
        'reverseToc': false,
      },
    };
    if (input != null) map.addAll(input);
    if ((map['bookUrl']?.toString() ?? '').isEmpty) {
      map['bookUrl'] = map['url']?.toString() ?? '';
    }
    if ((map['url']?.toString() ?? '').isEmpty) {
      map['url'] = map['bookUrl']?.toString() ?? '';
    }
    map.putIfAbsent('variable', () => '');
    return map;
  }

  static Map<String, Object?> _normalizeCallbackChapter(
    Map<String, Object?>? input, {
    required String baseUrl,
    required String bookUrl,
  }) {
    final map = <String, Object?>{
      'url': baseUrl,
      'title': '',
      'baseUrl': baseUrl,
      'bookUrl': bookUrl,
      'index': 0,
      'resourceUrl': baseUrl,
      'tag': '',
      'start': 0,
      'end': 0,
      'variable': '',
      'isVolume': false,
      'isVip': false,
      'isPay': false,
    };
    if (input != null) map.addAll(input);
    if ((map['url']?.toString() ?? '').isEmpty) map['url'] = baseUrl;
    if ((map['baseUrl']?.toString() ?? '').isEmpty) {
      map['baseUrl'] = map['url']?.toString() ?? baseUrl;
    }
    map.putIfAbsent('variable', () => '');
    return map;
  }

  static bool _scriptResultIsTrue(Object? value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is num) return value != 0;
    final text = value.toString().trim().toLowerCase();
    if (text.isEmpty) return false;
    return text != 'false' &&
        text != '0' &&
        text != 'null' &&
        text != 'undefined' &&
        text != 'no';
  }

  static Uint8List? _bytesFromCoverResult(Object? value) {
    if (value is Uint8List) return value;
    if (value is List<int>) return Uint8List.fromList(value);
    if (value is List) {
      if (value.isEmpty) return null;
      final out = Uint8List(value.length);
      for (var i = 0; i < value.length; i++) {
        final item = value[i];
        if (item is! num) return null;
        out[i] = item.toInt() & 0xff;
      }
      return out;
    }
    return null;
  }

  static Uint8List? _decodeCoverString(Object? value) {
    if (value is! String) return null;
    var text = value.trim();
    if (text.isEmpty) return null;
    if (text.startsWith('data:')) {
      final comma = text.indexOf(',');
      if (comma < 0) return null;
      text = text.substring(comma + 1);
    }
    final compact = text.replaceAll(RegExp(r'\s+'), '');
    if (compact.isEmpty) return null;
    try {
      final normalized = base64.normalize(compact);
      final bytes = base64Decode(normalized);
      if (_looksLikeImage(bytes)) return bytes;
    } catch (_) {
      // 非 Base64 字符串交由调用方回退。
    }
    return null;
  }

  static bool _looksLikeImage(List<int> bytes) {
    if (bytes.length < 4) return false;
    final b0 = bytes[0] & 0xff;
    final b1 = bytes[1] & 0xff;
    final b2 = bytes[2] & 0xff;
    final b3 = bytes[3] & 0xff;
    if (b0 == 0xff && b1 == 0xd8) return true;
    if (b0 == 0x89 && b1 == 0x50 && b2 == 0x4e && b3 == 0x47) return true;
    if (b0 == 0x47 && b1 == 0x49 && b2 == 0x46) return true;
    if (b0 == 0x52 && b1 == 0x49 && b2 == 0x46 && b3 == 0x46) return true;
    if (b0 == 0x42 && b1 == 0x4d) return true;
    return false;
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
      concurrentRate: sourceData['concurrentRate']?.toString() ?? '',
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
    String concurrentRate = '',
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
            concurrentRate: concurrentRate,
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
