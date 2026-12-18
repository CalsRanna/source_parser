import 'dart:async';
import 'dart:convert';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wick/legado/webview/legado_web_view_page.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/page/source_form_page.dart/source_login_page.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/view_model/explore_view_model.dart';
import 'package:wick_engine/legado/js/legado_js_host.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';
import 'package:wick_engine/legado/login/legado_login_manager.dart';
import 'package:wick_engine/legado/model/book_source.dart';
import 'package:wick_engine/legado/net/analyze_url.dart';
import 'package:wick_engine/legado/net/url_utils.dart';
import 'package:wick_engine/legado/source_codec.dart';
import 'package:wick_engine/legado/webview/legado_web_view_runner.dart';

/// 把 JS 宿主的 UI 动作（`java.startBrowser`、`java.searchBook` 等）分发给应用层。
class LegadoUiBridge {
  /// 应用当前使用的桥接实例，供登录页注册刷新回调。
  static LegadoUiBridge? instance;

  final GlobalKey<NavigatorState> navigatorKey;
  final LegadoSourceEngine engine;
  final LegadoLoginManager loginManager;

  /// 外部链接打开实现（测试可注入）。
  final Future<bool> Function(String url)? openExternalUrl;

  /// 普通刷新动作的扩展回调（如阅读页可注册 `refreshContent` 处理）。
  final void Function(String action, Map<String, Object?> params)?
  onRefreshAction;

  final List<Future<void> Function()> _loginRefreshHandlers = [];

  Future<void> _uiQueue = Future<void>.value();

  String? _lastMessage;
  DateTime? _lastMessageAt;

  /// 串行执行需要用户交互的 UI 动作（WebView、登录页、验证码弹窗），
  /// 保证同一时间只展示一个页面或弹窗，其余排队等待。
  Future<T> runExclusive<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _uiQueue = _uiQueue.then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  LegadoUiBridge({
    required this.navigatorKey,
    LegadoSourceEngine? engine,
    LegadoLoginManager? loginManager,
    this.openExternalUrl,
    this.onRefreshAction,
  }) : engine = engine ?? LegadoSourceEngine.instance,
       loginManager =
           loginManager ??
           LegadoLoginManager(engine ?? LegadoSourceEngine.instance);

  void addLoginRefreshHandler(Future<void> Function() handler) {
    _loginRefreshHandlers.add(handler);
  }

  /// 供 JS 宿主调用的同步入口。
  ///
  /// 延后到微任务执行，避免在 QuickJS 宿主回调栈内再次重入同一 JS 运行时。
  void dispatch(String action, Map<String, Object?> params) {
    Future<void>.microtask(() async {
      try {
        await handle(action, params);
      } catch (error) {
        _showMessage('操作执行失败: $error');
      }
    });
  }

  Future<void> handle(String action, Map<String, Object?> params) async {
    switch (action) {
      case 'toast':
      case 'longToast':
        _showMessage(
          params['text']?.toString() ?? '',
          long: action == 'longToast',
        );
        return;
      case 'copyText':
        final text = params['text']?.toString() ?? '';
        await Clipboard.setData(ClipboardData(text: text));
        _showMessage('已复制到剪贴板');
        return;
      case 'searchBook':
        await _openSearch(params['keyword']?.toString() ?? '', params);
        return;
      case 'startBrowser':
        await _openBrowser(params, html: _rawHtml(params['raw']));
        return;
      case 'showBrowser':
        await _openBrowser(
          params,
          html: params['html']?.toString() ?? '',
          javaScript: params['javaScript']?.toString(),
        );
        return;
      case 'showReadingBrowser':
        await _openBrowser(params);
        return;
      case 'reLoginView':
      case 'reUiView':
        await _refreshLoginView(params);
        return;
      case 'upLoginData':
        await _applyLoginData(params);
        return;
      case 'open':
        await _handleOpenRoute(params);
        return;
      case 'openUrl':
        await _launchExternal(params['url']?.toString() ?? '');
        return;
      case 'refreshExplore':
        await _refreshExplore();
        return;
      case 'refreshContent':
      case 'refreshBookInfo':
      case 'refreshBookToc':
      case 'refreshTocUrl':
        onRefreshAction?.call(action, params);
        return;
    }
  }

  /// 弹出验证码输入框（`java.getVerificationCode`）。
  Future<String?> promptVerificationCode(String url, LegadoJsHost host) async {
    return runExclusive(() async {
      final context = _navigatorContext();
      if (context == null) return '';
      try {
        final result = await showDialog<String>(
          context: context,
          builder: (_) => _VerificationCodeDialog(url: url.trim()),
        );
        return result ?? '';
      } catch (_) {
        return '';
      }
    });
  }

  void removeLoginRefreshHandler(Future<void> Function() handler) {
    _loginRefreshHandlers.remove(handler);
  }

  Future<void> _applyLoginData(Map<String, Object?> params) async {
    final source = _sourceFromParams(params);
    if (source == null) return;
    loginManager.applyLoginData(source, params['data']);
    await _notifyLoginViews();
  }

  LegadoWebViewRequest _buildWebViewRequest(
    Map<String, Object?> params, {
    String html = '',
    String? javaScript,
    bool interactive = false,
  }) {
    final source = _sourceFromParams(params);
    final rawUrl = params['url']?.toString() ?? '';
    var url = rawUrl;
    String method = 'GET';
    String? body;
    final headers = <String, String>{};
    if (rawUrl.trim().isNotEmpty) {
      try {
        final analyzeUrl = AnalyzeUrl(
          rawUrl,
          baseUrl: source?.bookSourceUrl ?? '',
          header: source == null ? '' : engine.headerFor(source),
          enabledCookieJar: source?.enabledCookieJar ?? true,
          sourceKey: source?.bookSourceUrl ?? '',
          concurrentRate: source?.concurrentRate ?? '',
          jsRuntime: engine.defaultJsRuntime,
          jsBindings: {
            if (source != null) 'source': engine.sourceBindingsFor(source),
          },
        );
        if (analyzeUrl.requestUrl.isNotEmpty) {
          url = analyzeUrl.requestUrl;
        }
        headers.addAll(analyzeUrl.headerMap);
        method = (analyzeUrl.customMethod ?? analyzeUrl.method.name)
            .toUpperCase();
        body = analyzeUrl.body;
      } catch (_) {
        // 非法 URL 保留原始字符串。
      }
      if (url.startsWith('data:')) {
        final comma = url.indexOf(',');
        if (comma > 0 && html.isEmpty) {
          final meta = url.substring(0, comma).toLowerCase();
          final payload = url.substring(comma + 1);
          try {
            html = meta.contains(';base64')
                ? utf8.decode(base64.decode(payload))
                : Uri.decodeComponent(payload);
          } catch (_) {
            // 非法 data URL 时忽略。
          }
        }
      }
      if (source != null && source.enabledCookieJar) {
        final key = source.bookSourceUrl;
        final cookieKey = LegadoUrlUtils.baseUrlOf(key) != null
            ? LegadoUrlUtils.subDomain(key)
            : key;
        final existing = headers.entries
            .where((entry) => entry.key.toLowerCase() == 'cookie')
            .map((entry) => entry.value)
            .firstOrNull;
        final merged = engine.cookieStore.merge(cookieKey, existing);
        if (merged.isNotEmpty) headers['Cookie'] = merged;
      }
    }
    return LegadoWebViewRequest(
      url: url,
      title: params['title']?.toString() ?? '',
      html: html,
      headers: headers,
      method: method,
      body: body == null ? null : utf8.encode(body),
      javaScript: javaScript,
      tag: source?.bookSourceUrl ?? '',
      interactive: interactive,
    );
  }

  SourceEntity? _entityFromParams(Map<String, Object?> params) {
    final source = _sourceFromParams(params);
    if (source == null) return null;
    return SourceCodec.fromLegado(source);
  }

  Future<void> _handleOpenRoute(Map<String, Object?> params) async {
    final route = params['route']?.toString().trim().toLowerCase() ?? '';
    final url = params['url']?.toString() ?? '';
    final title = params['title']?.toString() ?? '';
    switch (route) {
      case 'login':
        await _openLoginPage(params);
        return;
      case 'search':
        await _openSearch(url, params);
        return;
      case 'explore':
        if (url.trim().isNotEmpty) {
          await _openBrowser({...params, 'url': url, 'title': title});
          return;
        }
        return;
      default:
        if (title.isNotEmpty) _showMessage(title);
        if (_looksLikeUrl(url)) {
          await _launchExternal(url);
        }
        return;
    }
  }

  Future<void> _launchExternal(String rawUrl) async {
    final url = rawUrl.trim();
    if (url.isEmpty) return;
    try {
      final uri = Uri.parse(url);
      final opened =
          await (openExternalUrl?.call(url) ??
              launchUrl(uri, mode: LaunchMode.externalApplication));
      if (!opened) {
        _showMessage('无法打开链接: $url');
      }
    } catch (error) {
      _showMessage('无法打开链接: $error');
    }
  }

  bool _looksLikeUrl(String value) {
    final lower = value.trim().toLowerCase();
    return lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('legado://');
  }

  BuildContext? _navigatorContext() {
    try {
      return navigatorKey.currentContext;
    } catch (_) {
      return null;
    }
  }

  NavigatorState? _navigatorState() {
    try {
      return navigatorKey.currentState;
    } catch (_) {
      return null;
    }
  }

  Future<void> _notifyLoginViews() async {
    for (final handler in List<Future<void> Function()>.from(
      _loginRefreshHandlers,
    )) {
      await handler();
    }
  }

  Future<void> _openBrowser(
    Map<String, Object?> params, {
    String html = '',
    String? javaScript,
  }) async {
    final request = _buildWebViewRequest(
      params,
      html: html,
      javaScript: javaScript,
    );
    if (request.url.trim().isEmpty && request.html.trim().isEmpty) return;
    await runExclusive(() async {
      final navigator = _navigatorState();
      if (navigator == null) return;
      final result = await navigator.push<LegadoWebViewResult>(
        MaterialPageRoute(builder: (_) => LegadoWebViewPage(request: request)),
      );
      if (result == null) return;
      final source = _sourceFromParams(params);
      if (source != null && result.cookies.isNotEmpty) {
        loginManager.saveCookies(source, result.cookies);
      }
    });
  }

  Future<void> _openLoginPage(Map<String, Object?> params) async {
    final entity = _entityFromParams(params);
    if (entity == null) {
      _showMessage('当前上下文缺少书源信息');
      return;
    }
    await runExclusive(() async {
      final navigator = _navigatorState();
      if (navigator == null) return;
      await navigator.push<bool>(
        MaterialPageRoute(builder: (_) => SourceLoginPage(source: entity)),
      );
    });
  }

  Future<void> _openSearch(String keyword, Map<String, Object?> params) async {
    final context = _navigatorContext();
    if (context == null) return;
    final query = keyword.trim();
    try {
      await context.router.push(SearchRoute(credential: query));
    } catch (_) {
      if (context.mounted) {
        _showMessage(query.isEmpty ? '搜索关键词为空' : '无法打开搜索页');
      }
    }
  }

  String _rawHtml(Object? raw) {
    final text = raw?.toString() ?? '';
    if (text.trim().isEmpty) return '';
    return text.contains('<') ? text : '';
  }

  Future<void> _refreshExplore() async {
    try {
      final getIt = GetIt.instance;
      if (getIt.isRegistered<ExploreViewModel>()) {
        await getIt.get<ExploreViewModel>().refresh();
      }
    } catch (_) {
      // 发现页尚未初始化时忽略。
    }
  }

  Future<void> _refreshLoginView(Map<String, Object?> params) async {
    if (_loginRefreshHandlers.isNotEmpty) {
      await _notifyLoginViews();
      return;
    }
    await _openLoginPage(params);
  }

  void _showMessage(String message, {bool long = false}) {
    final text = message.trim();
    if (text.isEmpty) return;
    final context = _navigatorContext();
    if (context == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    // 相同提示短时间内去重，并以新提示替换旧提示，避免连续排队轰炸。
    final now = DateTime.now();
    if (text == _lastMessage &&
        _lastMessageAt != null &&
        now.difference(_lastMessageAt!) < const Duration(milliseconds: 1500)) {
      return;
    }
    _lastMessage = text;
    _lastMessageAt = now;
    messenger.removeCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(text),
        duration: Duration(seconds: long ? 4 : 2),
      ),
    );
  }

  LegadoBookSource? _sourceFromParams(Map<String, Object?> params) {
    final raw = params['source'];
    if (raw is! Map) return null;
    try {
      return LegadoBookSource.fromJson(
        raw.map((key, value) => MapEntry(key.toString(), value)),
      );
    } catch (_) {
      return null;
    }
  }
}

class _VerificationCodeDialog extends StatefulWidget {
  final String url;

  const _VerificationCodeDialog({required this.url});

  @override
  State<_VerificationCodeDialog> createState() =>
      _VerificationCodeDialogState();
}

class _VerificationCodeDialogState extends State<_VerificationCodeDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final image = _buildImage();
    return AlertDialog(
      title: const Text('请输入验证码'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 280,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (image != null) Center(child: image),
              if (image != null) const SizedBox(height: 12),
              if (widget.url.toLowerCase().startsWith('data:image/svg'))
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('当前验证码为 SVG 图片，请输入图片中显示的内容'),
                ),
              TextField(
                controller: _controller,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: '验证码',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(''),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('确定'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget? _buildImage() {
    final trimmed = widget.url;
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('data:image/') &&
        !lower.startsWith('data:image/svg')) {
      final comma = trimmed.indexOf(',');
      if (comma > 0) {
        try {
          final bytes = base64Decode(trimmed.substring(comma + 1));
          return Image.memory(bytes, height: 80);
        } catch (_) {
          return null;
        }
      }
      return null;
    }
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return Image.network(
        trimmed,
        height: 80,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      );
    }
    return null;
  }
}
