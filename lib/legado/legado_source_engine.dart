import 'dart:convert';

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
        'source': source.toJson(),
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
        if (source != null) 'source': source.toJson(),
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

  Future<List<Book>> search(Source source, String credential, {int page = 1}) {
    throw UnimplementedError('Legado 引擎搜索尚未实现：${source.name}');
  }

  Future<List<ExploreResult>> getExplore(Source source, {int page = 1}) {
    throw UnimplementedError('Legado 引擎发现尚未实现：${source.name}');
  }

  Future<Book> getInformation(Source source, String url) {
    throw UnimplementedError('Legado 引擎详情尚未实现：${source.name}');
  }

  Stream<ChapterEntity> getChapters(Source source, String url) {
    throw UnimplementedError('Legado 引擎目录尚未实现：${source.name}');
  }

  Future<String> getContent(
    Source source, {
    required String url,
    required String title,
    bool reacquire = false,
  }) {
    throw UnimplementedError('Legado 引擎正文尚未实现：${source.name}');
  }

  Stream<DebugResultEntity> debug(SourceEntity source) {
    throw UnimplementedError('Legado 引擎调试尚未实现：${source.name}');
  }
}
