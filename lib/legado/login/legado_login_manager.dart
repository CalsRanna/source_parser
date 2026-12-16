import 'dart:convert';

import 'package:source_parser/legado/legado_source_engine.dart';
import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/legado/net/analyze_url.dart';
import 'package:source_parser/legado/net/cookie_store.dart';
import 'package:source_parser/legado/net/url_utils.dart';

/// 书源登录方式。
enum LegadoLoginMode {
  /// 没有登录配置。
  none,

  /// 通过 `loginUi` 表单收集账号信息，再由 `login()` 脚本完成登录。
  form,

  /// `loginUrl` 为 JS 脚本，直接执行 `login()`。
  js,

  /// 打开 `loginUrl` 页面由用户在 WebView 中登录并保存 Cookie。
  webView,
}

/// `loginUi` 中的一行（输入框或按钮）。
class LegadoLoginField {
  const LegadoLoginField({
    required this.name,
    required this.type,
    this.defaultValue = '',
    this.style = '',
    this.action = '',
    this.raw = const <String, Object?>{},
  });

  final String name;
  final String type;
  final String defaultValue;
  final String style;
  final String action;
  final Map<String, Object?> raw;

  bool get isButton => type == 'button';
  bool get isPassword => type == 'password';
  bool get isSelect => type == 'select';
  bool get isToggle => type == 'toggle';

  factory LegadoLoginField.fromJson(Map<dynamic, dynamic> json) {
    final raw = <String, Object?>{};
    json.forEach((key, value) {
      raw[key.toString()] = value;
    });
    final name =
        (json['name'] ?? json['key'])?.toString() ?? '';
    return LegadoLoginField(
      name: name.trim(),
      type: json['type']?.toString() ?? 'text',
      defaultValue: json['default']?.toString() ?? '',
      style: json['style']?.toString() ?? '',
      action: json['action']?.toString() ?? '',
      raw: raw,
    );
  }
}

/// 书源 WebView 登录需要的地址与请求头。
class LegadoWebViewLoginRequest {
  const LegadoWebViewLoginRequest({
    required this.url,
    required this.headers,
  });

  final String url;
  final Map<String, String> headers;
}

/// Legado 书源登录流程管理。
class LegadoLoginManager {
  LegadoLoginManager([LegadoSourceEngine? engine])
      : engine = engine ?? LegadoSourceEngine.instance;

  final LegadoSourceEngine engine;

  static final _inlineJsPattern = RegExp(
    r'^\s*@js:([\s\S]*)$|^\s*<js>([\s\S]*?)</js>\s*$',
    caseSensitive: false,
  );

  /// 判断书源是否配置了登录 UI 表单。
  bool hasLoginForm(LegadoBookSource source) {
    final text = source.loginUi.trim();
    if (text.isEmpty) return false;
    return text.replaceAll(RegExp(r'\s+'), '') != '[]';
  }

  /// 判断 `loginUrl` 是否是可执行的 JS 登录脚本。
  bool isJavaScriptLogin(LegadoBookSource source) {
    final raw = source.loginUrl.trim();
    if (raw.isEmpty) return false;
    if (_inlineJsPattern.hasMatch(raw)) return true;
    if (_isUrl(raw)) return false;
    return true;
  }

  /// `loginUi` 是否为 v2 协议（`{"version":2,...}`）。
  bool isLoginUiV2(LegadoBookSource source) {
    final text = source.loginUi.trim();
    if (!text.startsWith('{')) return false;
    try {
      final decoded = jsonDecode(text);
      return decoded is Map && decoded['version'] == 2;
    } catch (_) {
      return false;
    }
  }

  LegadoLoginMode modeFor(LegadoBookSource source) {
    if (hasLoginForm(source)) return LegadoLoginMode.form;
    if (isJavaScriptLogin(source)) return LegadoLoginMode.js;
    if (source.loginUrl.trim().isNotEmpty) return LegadoLoginMode.webView;
    return LegadoLoginMode.none;
  }

  /// 提取 `loginUrl` 中的 JS 脚本（去掉 `@js:` / `<js>` 标记）。
  String? _loginScript(LegadoBookSource source) {
    final raw = source.loginUrl.trim();
    if (raw.isEmpty) return null;
    final match = _inlineJsPattern.firstMatch(raw);
    if (match != null) {
      return (match.group(1) ?? match.group(2) ?? '').trim();
    }
    return raw;
  }

  bool _isUrl(String value) {
    final lower = value.toLowerCase();
    return lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        value.startsWith('/');
  }

  /// 获取 WebView 登录应打开的地址与请求头。
  LegadoWebViewLoginRequest webViewLoginRequest(LegadoBookSource source) {
    final rawUrl = source.loginUrl.trim();
    final url = LegadoUrlUtils.absoluteUrl(source.bookSourceUrl, rawUrl);
    final analyzeUrl = AnalyzeUrl(
      rawUrl,
      baseUrl: source.bookSourceUrl,
      header: engine.headerFor(source),
      enabledCookieJar: source.enabledCookieJar,
      sourceKey: source.bookSourceUrl,
      jsRuntime: engine.defaultJsRuntime,
      jsBindings: {'source': engine.sourceBindingsFor(source)},
    );
    final headers = Map<String, String>.from(analyzeUrl.headerMap);
    if (source.enabledCookieJar) {
      final key = cookieKeyFor(source);
      final existing = headers.entries
          .where((entry) => entry.key.toLowerCase() == 'cookie')
          .map((entry) => entry.value)
          .firstOrNull;
      final merged = engine.cookieStore.merge(key, existing);
      if (merged.isNotEmpty) headers['Cookie'] = merged;
    }
    final resolved = analyzeUrl.requestUrl.isNotEmpty
        ? analyzeUrl.requestUrl
        : url;
    return LegadoWebViewLoginRequest(url: resolved, headers: headers);
  }

  /// 解析 `loginUi` 得到表单字段列表。
  Future<List<LegadoLoginField>> parseLoginUi(
    LegadoBookSource source, {
    Map<String, Object?>? variables,
  }) async {
    final raw = source.loginUi.trim();
    if (raw.isEmpty) return const [];
    final inlineMatch = _inlineJsPattern.firstMatch(raw);
    if (inlineMatch == null) {
      final direct = _parseRows(raw);
      if (direct != null) return direct;
    }
    final uiScript = inlineMatch != null
        ? (inlineMatch.group(1) ?? inlineMatch.group(2) ?? '').trim()
        : raw;
    if (uiScript.isEmpty) return const [];
    final loginScript = _loginScript(source);
    final prefix =
        loginScript != null && !_isUrl(loginScript) ? '$loginScript\n' : '';
    final result = await engine.evaluateJs(
      '$prefix$uiScript',
      bindings: {
        'source': engine.sourceBindingsFor(source),
        'result': <String, Object?>{},
        'baseUrl': source.bookSourceUrl,
        'book': <String, Object?>{},
        'chapter': <String, Object?>{},
      },
    );
    return _parseRows(result) ?? const [];
  }

  List<LegadoLoginField>? _parseRows(Object? value) {
    Object? decoded = value;
    if (decoded is String) {
      final text = decoded.trim();
      if (text.isEmpty) return null;
      try {
        decoded = jsonDecode(text);
      } catch (_) {
        return null;
      }
    }
    if (decoded is Map) {
      if (decoded['rows'] is List) {
        decoded = decoded['rows'];
      } else if (decoded['name'] != null || decoded['key'] != null) {
        decoded = [decoded];
      } else {
        return null;
      }
    }
    if (decoded is! List) return null;
    final fields = <LegadoLoginField>[];
    for (final item in decoded) {
      if (item is Map) {
        fields.add(LegadoLoginField.fromJson(item));
      }
    }
    return fields;
  }

  /// 读取已保存的登录信息；表单登录首次访问时用字段默认值初始化并保存。
  Future<Map<String, String>> loginInfoFor(LegadoBookSource source) async {
    final data = engine.sourceBindingsFor(source);
    final stored = _decodeStringMap(data['loginInfo']);
    if (stored != null) return stored;
    if (!hasLoginForm(source)) return <String, String>{};
    final fields = await parseLoginUi(source);
    final info = <String, String>{};
    for (final field in fields) {
      if (field.isButton || field.name.isEmpty) continue;
      info[field.name] = field.defaultValue;
    }
    if (info.isNotEmpty) {
      data['loginInfo'] = jsonEncode(info);
      engine.persistSourceState(source);
    }
    return info;
  }

  /// 保存登录信息（传空 Map 等同清除）。
  void saveLoginInfo(LegadoBookSource source, Map<String, String> info) {
    final data = engine.sourceBindingsFor(source);
    if (info.isEmpty) {
      data.remove('loginInfo');
    } else {
      data['loginInfo'] = jsonEncode(info);
    }
    engine.persistSourceState(source);
  }

  /// 保存登录 Header（JSON 字符串或 Map），若包含 Cookie 会同步写入 CookieStore。
  void saveLoginHeader(LegadoBookSource source, Object header) {
    final data = engine.sourceBindingsFor(source);
    final text = header is String ? header : jsonEncode(header);
    final map = _decodeStringMap(text);
    if (map == null || map.isEmpty) {
      data.remove('loginHeader');
    } else {
      data['loginHeader'] = jsonEncode(map);
      final cookie = map.entries
          .where((entry) => entry.key.toLowerCase() == 'cookie')
          .map((entry) => entry.value)
          .firstOrNull;
      if (cookie != null && cookie.trim().isNotEmpty) {
        engine.cookieStore.replaceCookie(cookieKeyFor(source), cookie);
      }
    }
    engine.persistSourceState(source);
  }

  /// 执行 JS 登录（对应 Legado `SourceLoginDialog.login`）。
  Future<void> login(
    LegadoBookSource source, {
    Map<String, String>? info,
  }) async {
    if (info != null) {
      saveLoginInfo(source, info);
    }
    final script = _loginScript(source);
    if (script == null || script.isEmpty || _isUrl(script)) {
      engine.persistSourceState(source);
      return;
    }
    final stored = _decodeStringMap(
          engine.sourceBindingsFor(source)['loginInfo'],
        ) ??
        info ??
        <String, String>{};
    final fullScript = '$script\n'
        "if (typeof login === 'function') { login.apply(this); } "
        "else { throw new Error('Function login not implements!!!'); }";
    await engine.evaluateJs(
      fullScript,
      bindings: {
        'source': engine.sourceBindingsFor(source),
        'result': Map<String, String>.from(stored),
        'baseUrl': source.bookSourceUrl,
        'book': <String, Object?>{},
        'chapter': <String, Object?>{},
        'isLongClick': false,
      },
    );
    engine.persistSourceState(source);
  }

  /// 保存 WebView 登录得到的 Cookie。
  void saveCookies(LegadoBookSource source, Map<String, String> cookies) {
    if (cookies.isEmpty) return;
    final key = cookieKeyFor(source);
    cookies.forEach((name, value) {
      if (name.trim().isNotEmpty) {
        engine.cookieStore.setCookie(key, name.trim(), value);
      }
    });
  }

  /// 保存一段 `a=1; b=2` 形式的 Cookie 字符串。
  void saveCookieHeader(LegadoBookSource source, String cookie) {
    if (cookie.trim().isEmpty) return;
    engine.cookieStore.replaceCookie(cookieKeyFor(source), cookie);
  }

  /// 清除书源登录信息、登录 Header 与 Cookie。
  void logout(LegadoBookSource source) {
    final data = engine.sourceBindingsFor(source);
    data.remove('loginInfo');
    data.remove('loginHeader');
    engine.persistSourceState(source);
    engine.cookieStore.clear(cookieKeyFor(source));
  }

  /// 计算书源 Cookie 隔离 key（与 `AnalyzeUrl.cookieKey` 保持一致）。
  String cookieKeyFor(LegadoBookSource source) {
    final key = source.bookSourceUrl;
    if (key.isEmpty) return '';
    return LegadoUrlUtils.baseUrlOf(key) != null
        ? LegadoUrlUtils.subDomain(key)
        : key;
  }

  static Map<String, String>? _decodeStringMap(Object? raw) {
    if (raw == null) return null;
    Object? decoded = raw;
    if (decoded is String) {
      final text = decoded.trim();
      if (text.isEmpty) return null;
      try {
        decoded = jsonDecode(text);
      } catch (_) {
        return null;
      }
    }
    if (decoded is! Map) return null;
    final result = <String, String>{};
    decoded.forEach((key, value) {
      result[key.toString()] = value?.toString() ?? '';
    });
    return result;
  }

  /// 解析 `Set-Cookie` 或 Cookie 头为键值对。
  static Map<String, String> parseCookieHeader(String cookie) {
    return LegadoCookieStore.parseCookieHeader(cookie);
  }
}
