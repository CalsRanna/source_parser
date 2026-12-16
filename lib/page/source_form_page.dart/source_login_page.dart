import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'package:source_parser/legado/legado_source_engine.dart';
import 'package:source_parser/legado/login/legado_login_manager.dart';
import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/legado/webview/webview_flutter_runner.dart';
import 'package:source_parser/model/source_entity.dart';

/// Legado 书源登录页面。
///
/// - `loginUi` 表单：收集字段后执行 `login()` 脚本；
/// - 纯 JS 登录：直接执行 `login()`；
/// - WebView 登录：打开 `loginUrl`，在页面加载后捕获 Cookie。
class SourceLoginPage extends StatefulWidget {
  const SourceLoginPage({super.key, required this.source});

  final SourceEntity source;

  @override
  State<SourceLoginPage> createState() => _SourceLoginPageState();
}

class _SourceLoginPageState extends State<SourceLoginPage> {
  final _manager = LegadoLoginManager();
  late final LegadoBookSource _source;

  LegadoLoginMode _mode = LegadoLoginMode.none;
  List<LegadoLoginField> _fields = const [];
  final Map<String, TextEditingController> _controllers = {};
  WebViewController? _webViewController;
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _source = LegadoSourceEngine.instance.parseEntity(widget.source);
    _init();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _init() async {
    _mode = _manager.modeFor(_source);
    try {
      if (_mode == LegadoLoginMode.form) {
        final info = await _manager.loginInfoFor(_source);
        final fields = await _manager.parseLoginUi(_source);
        for (final field in fields) {
          if (field.isButton || field.name.isEmpty) continue;
          _controllers[field.name] = TextEditingController(
            text: info[field.name] ?? field.defaultValue,
          );
        }
        _fields = fields;
      } else if (_mode == LegadoLoginMode.js) {
        await _manager.loginInfoFor(_source);
      } else if (_mode == LegadoLoginMode.webView) {
        await _initWebView();
      }
    } catch (error) {
      _error = error.toString();
    }
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _initWebView() async {
    final controller = WebViewController();
    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await controller.setNavigationDelegate(
      NavigationDelegate(
        onPageFinished: (_) async {
          await _captureCookies(controller);
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame == true && mounted) {
            setState(() => _error = '页面加载失败: ${error.description}');
          }
        },
      ),
    );
    final request = _manager.webViewLoginRequest(_source);
    await controller.loadRequest(
      Uri.parse(request.url),
      headers: request.headers,
    );
    if (mounted) {
      setState(() => _webViewController = controller);
    }
  }

  Future<void> _captureCookies(WebViewController controller) async {
    final cookies = await readWebViewCookies(controller);
    if (cookies.isNotEmpty) {
      _manager.saveCookies(_source, cookies);
    }
  }

  Future<void> _submitLogin() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      if (_mode == LegadoLoginMode.form) {
        final info = <String, String>{};
        for (final field in _fields) {
          if (field.isButton || field.name.isEmpty) continue;
          info[field.name] = _controllers[field.name]?.text ?? '';
        }
        await _manager.login(_source, info: info);
      } else if (_mode == LegadoLoginMode.js) {
        final info = await _manager.loginInfoFor(_source);
        await _manager.login(_source, info: info);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('登录信息已保存')),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _finishWebViewLogin() async {
    final controller = _webViewController;
    if (controller != null) {
      await _captureCookies(controller);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已保存登录 Cookie')),
    );
    Navigator.of(context).pop(true);
  }

  void _logout() {
    _manager.logout(_source);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已清除登录信息')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final actions = <Widget>[
      if (_mode == LegadoLoginMode.webView)
        TextButton(
          onPressed: _finishWebViewLogin,
          child: const Text('完成'),
        )
      else if (_mode == LegadoLoginMode.form || _mode == LegadoLoginMode.js)
        TextButton(
          onPressed: _submitting || _loading ? null : _submitLogin,
          child: const Text('登录'),
        ),
      PopupMenuButton<String>(
        onSelected: (value) {
          if (value == 'logout') _logout();
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'logout', child: Text('清除登录信息')),
        ],
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text('登录 · ${_source.bookSourceName}'),
        actions: actions,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_mode == LegadoLoginMode.webView) {
      final controller = _webViewController;
      return Column(
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Expanded(
            child: controller == null
                ? const Center(child: CircularProgressIndicator())
                : WebViewWidget(controller: controller),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (_mode == LegadoLoginMode.none)
          const Text('该书源未配置登录地址或登录表单。'),
        if (_mode == LegadoLoginMode.js)
          const Text('该书源通过 JS 脚本登录，点击右上角“登录”执行。'),
        ..._fields.where((field) => !field.isButton).map((field) {
          final controller = _controllers[field.name];
          if (controller == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              controller: controller,
              obscureText: field.isPassword,
              decoration: InputDecoration(
                labelText: field.name,
                border: const OutlineInputBorder(),
              ),
            ),
          );
        }),
        if (_mode == LegadoLoginMode.form || _mode == LegadoLoginMode.js)
          ElevatedButton(
            onPressed: _submitting ? null : _submitLogin,
            child: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('登录'),
          ),
      ],
    );
  }
}
