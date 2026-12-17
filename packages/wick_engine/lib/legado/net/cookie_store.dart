import 'dart:convert';
import 'dart:io';

/// Legado Cookie 存储。
///
/// 按书源（`bookSourceUrl`）隔离保存 Cookie；可选的 [storageFile] 用于持久化，
/// 否则仅保存在内存中。
class LegadoCookieStore {
  final File? storageFile;

  final Map<String, Map<String, String>> _cookies = {};
  bool _loaded = false;
  LegadoCookieStore({this.storageFile}) {
    if (storageFile != null && storageFile!.existsSync()) {
      try {
        final decoded = jsonDecode(storageFile!.readAsStringSync());
        if (decoded is Map) {
          decoded.forEach((key, value) {
            if (value is Map) {
              _cookies[key.toString()] = value.map(
                (k, v) => MapEntry(k.toString(), v.toString()),
              );
            }
          });
        }
      } catch (_) {
        // 损坏的持久化文件直接忽略。
      }
    }
  }

  /// 删除某个书源的全部 Cookie。
  void clear(String key) {
    _cookies.remove(key);
    _scheduleSave();
  }

  /// 获取某个书源的 Cookie 头字符串。
  String getCookie(String key) {
    final cookies = _cookies[key];
    if (cookies == null || cookies.isEmpty) return '';
    return _mapToHeader(cookies);
  }

  /// 确保已从持久化文件加载（异步读取版本）。
  Future<void> load() async {
    if (_loaded || storageFile == null) return;
    _loaded = true;
    try {
      if (await storageFile!.exists()) {
        final decoded = jsonDecode(await storageFile!.readAsString());
        if (decoded is Map) {
          decoded.forEach((key, value) {
            if (value is Map) {
              _cookies[key.toString()] = value.map(
                (k, v) => MapEntry(k.toString(), v.toString()),
              );
            }
          });
        }
      }
    } catch (_) {
      // 忽略损坏文件。
    }
  }

  /// 将存储的 Cookie 与请求中显式指定的 Cookie 合并，显式指定的同名项优先。
  String merge(String key, String? requestCookie) {
    final map = <String, String>{};
    map.addAll(_cookies[key] ?? const {});
    if (requestCookie != null && requestCookie.trim().isNotEmpty) {
      map.addAll(_cookieStringToMap(requestCookie));
    }
    return map.isEmpty ? '' : _mapToHeader(map);
  }

  /// 用一段 `a=1; b=2` 形式的 Cookie 合并并覆盖已有项。
  void replaceCookie(String key, String cookie) {
    if (cookie.trim().isEmpty) return;
    final cookies = _for(key);
    cookies.addAll(_cookieStringToMap(cookie));
    _scheduleSave();
  }

  /// 从响应的 `Set-Cookie` 头中保存 Cookie。
  void saveFromHeaders(String key, Iterable<String> setCookieHeaders) {
    var changed = false;
    final cookies = _for(key);
    for (final header in setCookieHeaders) {
      final pair = header.split(';').first.trim();
      final equalIndex = pair.indexOf('=');
      if (equalIndex <= 0) continue;
      final name = pair.substring(0, equalIndex).trim();
      final value = pair.substring(equalIndex + 1).trim();
      if (name.isEmpty) continue;
      if (_isExpired(header)) {
        if (cookies.remove(name) != null) changed = true;
        continue;
      }
      if (value.isEmpty) {
        if (cookies.remove(name) != null) changed = true;
        continue;
      }
      cookies[name] = value;
      changed = true;
    }
    if (changed) _scheduleSave();
  }

  /// 按内存字典更新 Cookie（供 JS `cookie.setCookie` 等使用）。
  void setCookie(String key, String name, String value) {
    _for(key)[name] = value;
    _scheduleSave();
  }

  Map<String, dynamic> toJson() {
    return _cookies.map(
      (key, value) => MapEntry(key, Map<String, String>.from(value)),
    );
  }

  Map<String, String> _for(String key) {
    return _cookies.putIfAbsent(key, () => <String, String>{});
  }

  void _scheduleSave() {
    final file = storageFile;
    if (file == null) return;
    try {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(jsonEncode(_cookies));
    } catch (_) {
      // 持久化失败不影响当次请求。
    }
  }

  static Map<String, String> parseCookieHeader(String cookie) {
    return _cookieStringToMap(cookie);
  }

  static Map<String, String> _cookieStringToMap(String cookie) {
    final map = <String, String>{};
    for (final pair in cookie.split(';')) {
      final equalIndex = pair.indexOf('=');
      if (equalIndex <= 0) continue;
      final name = pair.substring(0, equalIndex).trim();
      final value = pair.substring(equalIndex + 1).trim();
      if (name.isNotEmpty) map[name] = value;
    }
    return map;
  }

  static bool _isExpired(String header) {
    final lower = header.toLowerCase();
    final maxAgeMatch = RegExp(r'max-age=(-?\d+)').firstMatch(lower);
    if (maxAgeMatch != null) {
      final seconds = int.tryParse(maxAgeMatch.group(1)!) ?? 0;
      if (seconds <= 0) return true;
    }
    final expiresMatch = RegExp(
      r'expires=([^;]+)',
      caseSensitive: false,
    ).firstMatch(header);
    if (expiresMatch != null) {
      try {
        final date = HttpDate.parse(expiresMatch.group(1)!.trim());
        if (date.isBefore(DateTime.now().toUtc())) return true;
      } catch (_) {
        // 无法解析的 Expires 忽略。
      }
    }
    return false;
  }

  static String _mapToHeader(Map<String, String> map) {
    return map.entries.map((entry) => '${entry.key}=${entry.value}').join('; ');
  }
}
