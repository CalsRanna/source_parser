import 'dart:convert';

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
  LegadoSourceEngine._();

  static final LegadoSourceEngine instance = LegadoSourceEngine._();

  /// 全局 Cookie 存储（后续可替换为文件持久化实例）。
  final LegadoCookieStore cookieStore = LegadoCookieStore();

  LegadoHttpClient? _httpClient;

  /// 默认 HTTP 客户端。
  LegadoHttpClient get httpClient =>
      _httpClient ??= LegadoHttpClient(cookieStore: cookieStore);

  /// 全局 JS `cache` 对象存储。
  final LegadoJsCache jsCache = LegadoJsCache();

  final Map<String, Map<String, Object?>> _sourceBindingCache = {};

  /// 获取书源在 JS 中的 `source` 绑定对象（按书源 URL 复用，保留书源变量）。
  Map<String, Object?> sourceBindingsFor(LegadoBookSource source) {
    final key = source.bookSourceUrl;
    final fresh = <String, Object?>{...source.toJson()};
    final cached = _sourceBindingCache[key];
    if (cached != null) {
      final variable = cached['variable'];
      cached.addAll(fresh);
      if (variable != null) cached['variable'] = variable;
      cached.putIfAbsent('variable', () => '');
      return cached;
    }
    fresh.putIfAbsent('variable', () => '');
    _sourceBindingCache[key] = fresh;
    return fresh;
  }

  /// 默认 JS 运行时（QuickJS；原生库不可用时回退到表达式求值器）。
  late final LegadoQuickJsRuntime defaultJsRuntime = LegadoQuickJsRuntime(
    host: LegadoJsHost(cookieStore: cookieStore, cache: jsCache),
    resolver: _resolveJsRequest,
    fallback: const LegadoExpressionJsRuntime(),
  );

  Future<Map<String, Object?>> _resolveJsRequest(
    LegadoJsPendingRequest request,
    LegadoJsHost host,
  ) {
    final resolver = LegadoJsNetworkResolver(
      httpClient: httpClient,
      jsRuntime: defaultJsRuntime,
    );
    return resolver.resolve(request, host);
  }

  /// 使用默认（或指定）JS 运行时异步执行脚本，自动完成 `java.ajax` 等
  /// 网络请求的中断-重放。
  Future<Object?> evaluateJs(
    String script, {
    Map<String, Object?> bindings = const {},
    LegadoJsRuntime? jsRuntime,
  }) {
    final runtime = jsRuntime ?? defaultJsRuntime;
    if (runtime is LegadoAsyncJsRuntime) {
      return runtime.evaluateAsync(script, bindings);
    }
    return Future.value(runtime.evaluate(script, bindings));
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
      header: source.header,
      enabledCookieJar: source.enabledCookieJar,
      sourceKey: source.bookSourceUrl,
      jsRuntime: jsRuntime ?? defaultJsRuntime,
      jsBindings: {
        'source': sourceBindingsFor(source),
        ...jsBindings,
      },
      extraParams: extraParams,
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
  }) {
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
    return (client ?? httpClient).request(
      analyzeUrl,
      useCache: useCache,
      reacquire: reacquire,
    );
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
    );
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

  LegadoFlowRunner _flowRunner(Source source) {
    return LegadoFlowRunner(
      engine: this,
      source: parse(source),
      sourceId: source.id,
    );
  }

  Future<List<Book>> search(
    Source source,
    String credential, {
    int page = 1,
  }) {
    return _flowRunner(source).search(credential, page: page);
  }

  Future<List<ExploreResult>> getExplore(Source source, {int page = 1}) {
    return _flowRunner(source).explore(page: page);
  }

  Future<Book> getInformation(Source source, String url) {
    return _flowRunner(source).getBookInfo(url);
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
      final html = trace.searchHtml.isEmpty ? error.toString() : trace.searchHtml;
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
      final html =
          trace.informationHtml.isEmpty ? error.toString() : trace.informationHtml;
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
