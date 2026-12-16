import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:source_parser/legado/webview/legado_web_view_runner.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// 从 WebView 当前页面读取 `document.cookie`。
///
/// 注意：受平台 API 限制，仅能读取非 HttpOnly Cookie；登录页面若使用
/// HttpOnly Cookie，建议通过请求头或 JS 登录逻辑补充。
Future<Map<String, String>> readWebViewCookies(
  WebViewController controller,
) async {
  try {
    final raw =
        await controller.runJavaScriptReturningResult('document.cookie');
    final text = WebViewFlutterLegadoRunner.normalizeJsResult(raw);
    if (text.trim().isEmpty) return const {};
    return _parseCookieHeader(text);
  } catch (_) {
    return const {};
  }
}

Map<String, String> _parseCookieHeader(String cookie) {
  final result = <String, String>{};
  for (final pair in cookie.split(';')) {
    final index = pair.indexOf('=');
    if (index <= 0) continue;
    final name = pair.substring(0, index).trim();
    final value = pair.substring(index + 1).trim();
    if (name.isNotEmpty) result[name] = value;
  }
  return result;
}

/// 基于 `webview_flutter` 的后台 WebView 执行器（Android / iOS / macOS）。
///
/// 与 Legado `BackstageWebView` 行为对齐：
/// - 支持直接打开 URL 或载入 HTML；
/// - 页面加载完成后执行 JS（缺省返回 `document.documentElement.outerHTML`）；
/// - 支持 `overrideUrlRegex` 拦截跳转地址、`sourceRegex` 从资源记录中嗅探地址；
/// - 规则 `@webJs` 场景会注入 `window.result` 与 `window.source`。
class WebViewFlutterLegadoRunner implements LegadoWebViewRunner {
  final String? userAgent;

  /// 交互式请求（`startBrowserAwait`）的页面展示实现。
  final LegadoInteractiveWebViewHandler? interactiveHandler;

  WebViewFlutterLegadoRunner({
    this.userAgent,
    this.interactiveHandler,
  });

  @override
  Future<LegadoWebViewResult> load(LegadoWebViewRequest request) async {
    final interactive = interactiveHandler;
    if (request.interactive && interactive != null) {
      return interactive(request);
    }
    final stopwatch = Stopwatch()..start();
    final WebViewController controller;
    try {
      controller = WebViewController();
    } catch (error) {
      throw LegadoWebViewException('当前平台不支持 WebView: $error');
    }
    final loaded = Completer<_LoadedPage>();
    final timeout = Duration(
      milliseconds: request.timeoutMs != null && request.timeoutMs! > 0
          ? request.timeoutMs!
          : 60000,
    );

    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    if (userAgent != null && userAgent!.isNotEmpty) {
      await controller.setUserAgent(userAgent);
    }

    final overrideRegex = _compileRegex(request.overrideUrlRegex);
    await controller.setNavigationDelegate(
      NavigationDelegate(
        onPageFinished: (url) async {
          if (!loaded.isCompleted) {
            try {
              final cookies = await readWebViewCookies(controller);
              loaded.complete(_LoadedPage(url: url, cookies: cookies));
            } catch (_) {
              loaded.complete(_LoadedPage(url: url, cookies: const {}));
            }
          }
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame == true && !loaded.isCompleted) {
            loaded.completeError(
              LegadoWebViewException('WebView 加载失败: ${error.description}'),
            );
          }
        },
        onNavigationRequest: (navigation) {
          if (overrideRegex != null &&
              overrideRegex.hasMatch(navigation.url) &&
              !loaded.isCompleted) {
            loaded.complete(
              _LoadedPage(
                url: navigation.url,
                cookies: const {},
                overrideBody: navigation.url,
              ),
            );
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
      ),
    );

    try {
      if (request.html.isNotEmpty) {
        await controller.loadHtmlString(
          request.html,
          baseUrl: request.url.isEmpty ? null : request.url,
        );
      } else if (request.method.toUpperCase() == 'POST') {
        await controller.loadRequest(
          Uri.parse(request.url),
          method: LoadRequestMethod.post,
          headers: request.headers,
          body: request.body == null ? null : Uint8List.fromList(request.body!),
        );
      } else {
        await controller.loadRequest(
          Uri.parse(request.url),
          headers: request.headers,
        );
      }

      final page = await loaded.future.timeout(
        timeout,
        onTimeout: () => throw const LegadoWebViewException('WebView 加载超时'),
      );

      if (request.delayMs > 0) {
        await Future<void>.delayed(Duration(milliseconds: request.delayMs));
      }

      if (page.overrideBody != null) {
        return LegadoWebViewResult(
          url: page.url,
          body: page.overrideBody!,
          callTimeMs: stopwatch.elapsedMilliseconds,
        );
      }

      // 注入规则 `@webJs` 需要的 window.result / window.source。
      if (request.result != null) {
        await controller.runJavaScript(
          'window.result = ${jsonEncode(request.result)};',
        );
      }
      if (request.source != null) {
        try {
          await controller.runJavaScript(
            'if (typeof window.source === "undefined") { '
            'window.source = ${jsonEncode(request.source)}; }',
          );
        } catch (_) {
          // source 数据无法序列化时忽略注入。
        }
      }

      final sourceRegex = _compileRegex(request.sourceRegex);
      if (sourceRegex != null) {
        final matched = normalizeJsResult(
          await controller.runJavaScriptReturningResult(
            '(() => { const list = performance.getEntriesByType("resource")'
            '.map(e => e.name); const re = new RegExp('
            '${jsonEncode(request.sourceRegex)}); '
            'for (const item of list) { if (re.test(item)) return item; } '
            'return ""; })()',
          ),
        );
        if (matched.isNotEmpty) {
          return LegadoWebViewResult(
            url: page.url,
            body: matched,
            callTimeMs: stopwatch.elapsedMilliseconds,
          );
        }
      }

      final script =
          request.javaScript != null && request.javaScript!.isNotEmpty
              ? request.javaScript!
              : 'document.documentElement.outerHTML';
      final raw = await controller.runJavaScriptReturningResult(script);
      return LegadoWebViewResult(
        url: page.url,
        body: normalizeJsResult(raw),
        cookies: page.cookies,
        callTimeMs: stopwatch.elapsedMilliseconds,
      );
    } on LegadoWebViewException {
      rethrow;
    } catch (error) {
      throw LegadoWebViewException('WebView 执行失败: $error');
    }
  }

  static RegExp? _compileRegex(String? pattern) {
    if (pattern == null || pattern.trim().isEmpty) return null;
    try {
      return RegExp(pattern.trim());
    } catch (_) {
      return null;
    }
  }

  static String normalizeJsResult(Object? raw) {
    if (raw == null) return '';
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed == 'null' || trimmed == 'undefined') return '';
      if (trimmed.length >= 2 &&
          trimmed.startsWith('"') &&
          trimmed.endsWith('"')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is String) return decoded;
        } catch (_) {
          // 不是合法 JSON 字符串时按原文返回。
        }
      }
      return raw;
    }
    if (raw is num || raw is bool) return raw.toString();
    try {
      return jsonEncode(raw);
    } catch (_) {
      return raw.toString();
    }
  }
}

class _LoadedPage {
  final String url;

  final Map<String, String> cookies;
  final String? overrideBody;
  const _LoadedPage({
    required this.url,
    required this.cookies,
    this.overrideBody,
  });
}
