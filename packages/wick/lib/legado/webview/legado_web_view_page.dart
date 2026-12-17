import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick_engine/legado/webview/legado_web_view_runner.dart';
import 'package:wick/legado/webview/webview_flutter_runner.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:wick/design/design.dart';

/// 打开一个可见的 WebView 页面并等待用户完成操作。
Future<LegadoWebViewResult> presentLegadoWebViewPage(
  GlobalKey<NavigatorState> navigatorKey,
  LegadoWebViewRequest request,
) async {
  final navigator = navigatorKey.currentState;
  if (navigator == null) {
    throw const LegadoWebViewException('无法打开 WebView 页面：导航器尚未就绪');
  }
  final result = await navigator.push<LegadoWebViewResult>(
    MaterialPageRoute(builder: (_) => LegadoWebViewPage(request: request)),
  );
  return result ?? LegadoWebViewResult(url: request.url, body: '');
}

/// 交互式 WebView 页面。
///
/// 用于 `java.startBrowser` / `java.showBrowser` / `java.startBrowserAwait`
/// 等需要用户操作或查看的浏览场景。点击右上角“完成”或系统返回时会读取
/// 当前页面 HTML 与 `document.cookie`，并作为 [LegadoWebViewResult] 返回。
class LegadoWebViewPage extends StatefulWidget {
  final LegadoWebViewRequest request;

  const LegadoWebViewPage({super.key, required this.request});

  @override
  State<LegadoWebViewPage> createState() => _LegadoWebViewPageState();
}

class _LegadoWebViewPageState extends State<LegadoWebViewPage> {
  WebViewController? _controller;
  String _currentUrl = '';
  String? _error;
  bool _loading = true;
  bool _finishing = false;

  @override
  void dispose() {
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.request.url;
    _init();
  }

  Widget _buildBody() {
    final controller = _controller;
    return Column(
      children: [
        if (_error != null)
          Container(
            width: double.infinity,
            color: Theme.of(context).colorScheme.errorContainer,
            padding: const EdgeInsets.all(12),
            child: Text(
              _error!,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onErrorContainer,
              ),
            ),
          ),
        Expanded(
          child: Stack(
            children: [
              if (controller != null)
                WebViewWidget(controller: controller)
              else
                const SizedBox.shrink(),
              if (_loading) const Center(child: M3ELoadingIndicator(size: 40)),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    try {
      final controller = _controller;
      var body = '';
      final cookies = <String, String>{};
      if (controller != null) {
        cookies.addAll(await readWebViewCookies(controller));
        final request = widget.request;
        final script =
            request.javaScript != null && request.javaScript!.isNotEmpty
            ? request.javaScript!
            : 'document.documentElement.outerHTML';
        try {
          final raw = await controller.runJavaScriptReturningResult(script);
          body = WebViewFlutterLegadoRunner.normalizeJsResult(raw);
        } catch (_) {
          body = '';
        }
      }
      if (!mounted) return;
      Navigator.of(context).pop(
        LegadoWebViewResult(
          url: _currentUrl.isEmpty ? widget.request.url : _currentUrl,
          body: body,
          cookies: cookies,
        ),
      );
    } finally {
      _finishing = false;
    }
  }

  Future<void> _init() async {
    final request = widget.request;
    final controller = WebViewController();
    try {
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      final userAgent = request.headers.entries
          .where((entry) => entry.key.toLowerCase() == 'user-agent')
          .map((entry) => entry.value)
          .firstOrNull;
      if (userAgent != null && userAgent.isNotEmpty) {
        await controller.setUserAgent(userAgent);
      }
      final overrideRegex = request.overrideUrlRegex?.trim().isNotEmpty == true
          ? RegExp(request.overrideUrlRegex!.trim())
          : null;
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (url) async {
            _currentUrl = url;
            if (!mounted) return;
            setState(() => _loading = false);
            if (request.javaScript != null && request.javaScript!.isNotEmpty) {
              try {
                await controller.runJavaScript(request.javaScript!);
              } catch (_) {
                // 注入脚本失败不应阻断浏览。
              }
            }
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == true && mounted) {
              setState(() {
                _loading = false;
                _error = '页面加载失败: ${error.description}';
              });
            }
          },
          onNavigationRequest: (navigation) {
            if (overrideRegex != null &&
                overrideRegex.hasMatch(navigation.url)) {
              _currentUrl = navigation.url;
            }
            return NavigationDecision.navigate;
          },
        ),
      );
      if (request.html.isNotEmpty) {
        final base = request.url.startsWith('http') ? request.url : null;
        await controller.loadHtmlString(request.html, baseUrl: base);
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
      if (!mounted) return;
      setState(() => _controller = controller);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.request.title.trim();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          unawaited(_finish());
        }
      },
      child: Scaffold(
        appBar: AppBar(
          scrolledUnderElevation: 0,
          title: Text(title.isEmpty ? '浏览器' : title),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IconButton.filledTonal(
                tooltip: '完成',
                onPressed: _finish,
                icon: const Icon(HugeIcons.strokeRoundedTick02, size: 20),
              ),
            ),
          ],
        ),
        body: _buildBody(),
      ),
    );
  }
}
