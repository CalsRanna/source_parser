/// WebView 执行失败。
class LegadoWebViewException implements Exception {
  final String message;

  const LegadoWebViewException(this.message);

  @override
  String toString() => 'LegadoWebViewException: $message';
}

/// 一次 WebView 加载/执行请求。
///
/// 对应 Legado 的 `BackstageWebView` 参数：
/// - [html] 非空时以 `loadDataWithBaseURL` 方式载入 HTML，否则打开 [url]；
/// - [javaScript] 在页面加载完成后执行，缺省返回整个页面 HTML；
/// - [result] 为规则 `@webJs` 场景下暴露给页面脚本的 `window.result`（JSON 文本）；
/// - [sourceRegex] / [overrideUrlRegex] 用于嗅探资源或跳转地址。
class LegadoWebViewRequest {
  final String url;
  final String title;

  final String html;
  final String method;
  final Map<String, String> headers;
  final List<int>? body;
  final String? javaScript;
  final String? result;
  final Map<String, Object?>? source;
  final String? tag;
  final bool isRule;
  final bool cacheFirst;
  final String? sourceRegex;
  final String? overrideUrlRegex;
  final int delayMs;
  final int? timeoutMs;

  /// 是否需要展示可见页面等待用户操作（`startBrowserAwait` 等）。
  final bool interactive;
  const LegadoWebViewRequest({
    this.url = '',
    this.title = '',
    this.html = '',
    this.method = 'GET',
    this.headers = const <String, String>{},
    this.body,
    this.javaScript,
    this.result,
    this.source,
    this.tag,
    this.isRule = false,
    this.cacheFirst = false,
    this.sourceRegex,
    this.overrideUrlRegex,
    this.delayMs = 0,
    this.timeoutMs,
    this.interactive = false,
  });
}

/// 交互式 WebView 展示回调：用于 `startBrowserAwait` 等需要用户操作后返回的流程。
typedef LegadoInteractiveWebViewHandler = Future<LegadoWebViewResult> Function(
  LegadoWebViewRequest request,
);

/// WebView 加载/脚本执行结果。
class LegadoWebViewResult {
  final String url;

  final String body;
  final int statusCode;
  final Map<String, List<String>> headers;
  final Map<String, String> cookies;
  final int callTimeMs;
  const LegadoWebViewResult({
    required this.url,
    required this.body,
    this.statusCode = 200,
    this.headers = const <String, List<String>>{},
    this.cookies = const <String, String>{},
    this.callTimeMs = 0,
  });
}

/// 可注入的 WebView 执行器抽象。
///
/// 单元测试中可替换为内存实现；Flutter 端由 `webview_flutter` 实现。
abstract class LegadoWebViewRunner {
  Future<LegadoWebViewResult> load(LegadoWebViewRequest request);
}
