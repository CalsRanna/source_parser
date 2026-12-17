import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/legado/ui/legado_ui_bridge.dart';
import 'package:wick/legado/webview/webview_flutter_runner.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/util/dialog_util.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';
import 'package:wick_engine/legado/login/legado_login_manager.dart';
import 'package:wick_engine/legado/model/book_source.dart';

/// Legado 书源登录页面。
///
/// - `loginUi` 表单：收集字段后执行 `login()` 脚本或按钮 `action`；
/// - 纯 JS 登录：直接执行 `login()`；
/// - WebView 登录：打开 `loginUrl`，在页面加载后捕获 Cookie。
class SourceLoginPage extends StatefulWidget {
  final SourceEntity source;

  const SourceLoginPage({super.key, required this.source});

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
  Widget build(BuildContext context) {
    final actions = <Widget>[
      if (_mode == LegadoLoginMode.webView)
        IconButton.filledTonal(
          tooltip: '完成',
          onPressed: _finishWebViewLogin,
          icon: const Icon(HugeIcons.strokeRoundedTick02, size: 20),
        )
      else if (_mode == LegadoLoginMode.form || _mode == LegadoLoginMode.js)
        IconButton.filledTonal(
          tooltip: '登录',
          onPressed: _submitting || _loading ? null : _submitLogin,
          icon: const Icon(HugeIcons.strokeRoundedLogin03, size: 20),
        ),
      PopupMenuButton<String>(
        tooltip: '更多',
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
        scrolledUnderElevation: 0,
        title: Text('登录 · ${_source.bookSourceName}'),
        actions: actions,
      ),
      body: _buildBody(),
    );
  }

  @override
  void dispose() {
    LegadoUiBridge.instance?.removeLoginRefreshHandler(_reloadLoginView);
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _source = LegadoSourceEngine.instance.parse(widget.source);
    LegadoUiBridge.instance?.addLoginRefreshHandler(_reloadLoginView);
    _init();
  }

  void _applyFields(
    List<LegadoLoginField> fields,
    Map<String, String> info, {
    bool preserveInput = true,
  }) {
    final activeNames = <String>{};
    for (final field in fields) {
      if (field.isButton || field.isLabel || field.name.isEmpty) continue;
      activeNames.add(field.name);
      final existing = _controllers[field.name];
      if (existing != null) {
        if (!preserveInput) {
          existing.text = info[field.name] ?? field.defaultValue;
        }
      } else {
        _controllers[field.name] = TextEditingController(
          text: info[field.name] ?? field.defaultValue,
        );
      }
    }
    final removed = _controllers.keys
        .where((name) => !activeNames.contains(name))
        .toList();
    for (final name in removed) {
      _controllers.remove(name)?.dispose();
    }
    _fields = fields;
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: M3ELoadingIndicator(size: 40));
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
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          Expanded(
            child: controller == null
                ? const Center(child: M3ELoadingIndicator(size: 40))
                : WebViewWidget(controller: controller),
          ),
        ],
      );
    }
    final hasActionButtons = _fields.any((field) => field.isButton);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _error!,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ),
        if (_mode == LegadoLoginMode.none)
          Text(
            '该书源未配置登录地址或登录表单。',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        if (_mode == LegadoLoginMode.js)
          Text(
            '该书源通过 JS 脚本登录，点击右上角“登录”执行。',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ..._buildFields(),
        if (_mode == LegadoLoginMode.form && !hasActionButtons)
          M3EExpressiveButton(
            label: _submitting ? '登录中…' : '登录',
            icon: HugeIcons.strokeRoundedLogin03,
            expanded: true,
            large: true,
            onPressed: _submitting ? null : _submitLogin,
          ),
      ],
    );
  }

  List<Widget> _buildFields() {
    final widgets = <Widget>[];
    for (final field in _fields) {
      if (field.isLabel) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              field.name,
              style: context.m3eText.titleSmallEmphasized.copyWith(
                color: context.colorScheme.onSurface,
              ),
            ),
          ),
        );
        continue;
      }
      if (field.isButton) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: M3EExpressiveButton(
              label: field.name,
              variant: M3EButtonVariant.outlined,
              expanded: true,
              onPressed: _submitting
                  ? null
                  : () {
                      final action = field.action.trim();
                      if (action.isEmpty) {
                        _submitLogin();
                      } else {
                        _runFieldAction(field);
                      }
                    },
            ),
          ),
        );
        continue;
      }
      final controller = _controllers[field.name];
      if (controller == null) continue;
      if (field.isSelect && field.options.isNotEmpty) {
        final value = field.options.contains(controller.text)
            ? controller.text
            : field.options.first;
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InputDecorator(
              decoration: InputDecoration(labelText: field.name),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: value,
                  isExpanded: true,
                  items: field.options
                      .map(
                        (item) =>
                            DropdownMenuItem(value: item, child: Text(item)),
                      )
                      .toList(),
                  onChanged: _submitting
                      ? null
                      : (selected) {
                          if (selected == null) return;
                          controller.text = selected;
                          setState(() {});
                        },
                ),
              ),
            ),
          ),
        );
        continue;
      }
      if (field.isToggle) {
        final options = field.options.isNotEmpty
            ? field.options
            : const ['❎', '☑️'];
        final current = options.contains(controller.text)
            ? controller.text
            : options.first;
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: M3EExpressiveButton(
              label: '${field.name}：$current',
              variant: M3EButtonVariant.tonal,
              expanded: true,
              onPressed: _submitting
                  ? null
                  : () {
                      final index = options.indexOf(current);
                      controller.text = options[(index + 1) % options.length];
                      setState(() {});
                    },
            ),
          ),
        );
        continue;
      }
      final hasAction = field.action.trim().isNotEmpty;
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: controller,
            obscureText: field.isPassword,
            decoration: InputDecoration(
              labelText: field.name,
              suffixIcon: hasAction
                  ? IconButton(
                      tooltip: '执行',
                      onPressed: _submitting
                          ? null
                          : () => _runFieldAction(field),
                      icon: const Icon(HugeIcons.strokeRoundedTick02),
                    )
                  : null,
            ),
          ),
        ),
      );
    }
    return widgets;
  }

  Future<void> _captureCookies(WebViewController controller) async {
    final cookies = await readWebViewCookies(controller);
    if (cookies.isNotEmpty) {
      _manager.saveCookies(_source, cookies);
    }
  }

  Future<Map<String, String>> _collectInfo() async {
    final stored = await _manager.loginInfoFor(_source);
    final info = <String, String>{...stored};
    for (final field in _fields) {
      if (field.isButton || field.isLabel || field.name.isEmpty) continue;
      final controller = _controllers[field.name];
      if (controller != null) {
        info[field.name] = controller.text;
      }
    }
    return info;
  }

  Future<void> _finishWebViewLogin() async {
    final controller = _webViewController;
    if (controller != null) {
      await _captureCookies(controller);
    }
    if (!mounted) return;
    DialogUtil.snackBar('已保存登录 Cookie');
    Navigator.of(context).pop(true);
  }

  Future<void> _init() async {
    _mode = _manager.modeFor(_source);
    try {
      if (_mode == LegadoLoginMode.form) {
        final info = await _manager.loginInfoFor(_source);
        final fields = await _manager.parseLoginUi(_source);
        _applyFields(fields, info);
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

  void _logout() {
    _manager.logout(_source);
    DialogUtil.snackBar('已清除登录信息');
  }

  Future<void> _reloadLoginView() async {
    if (!mounted || _mode != LegadoLoginMode.form) return;
    try {
      final fields = await _manager.parseLoginUi(_source);
      final info = await _manager.loginInfoFor(_source);
      if (!mounted) return;
      setState(() {
        _applyFields(fields, info, preserveInput: false);
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
      }
    }
  }

  Future<void> _runFieldAction(LegadoLoginField field) async {
    final action = field.action.trim();
    if (_submitting || action.isEmpty) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final info = await _collectInfo();
      await _manager.runLoginAction(_source, action, info: info);
      if (!mounted) return;
      await _reloadLoginView();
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

  Future<void> _submitLogin() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      if (_mode == LegadoLoginMode.form) {
        final info = await _collectInfo();
        await _manager.login(_source, info: info);
      } else if (_mode == LegadoLoginMode.js) {
        final info = await _manager.loginInfoFor(_source);
        await _manager.login(_source, info: info);
      }
      if (!mounted) return;
      DialogUtil.snackBar('登录信息已保存');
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
}
