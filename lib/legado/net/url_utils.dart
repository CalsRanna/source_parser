/// Legado 网络层的 URL 与编码辅助函数。
class LegadoUrlUtils {
  static final _ipPattern = RegExp(r'^(\d{1,3}\.){3}\d{1,3}$');

  static const _multiPartTlds = {
    'com',
    'net',
    'org',
    'gov',
    'edu',
    'co',
    'ac',
    'mil',
  };

  LegadoUrlUtils._();

  /// 补全相对地址为绝对地址，对应 `NetworkUtils.getAbsoluteURL`。
  static String absoluteUrl(String baseUrl, String relativePath) {
    final relative = relativePath.trim();
    if (baseUrl.isEmpty) return relative;
    final lower = relative.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return relative;
    }
    if (relative.startsWith('data:')) return relative;
    if (lower.startsWith('javascript')) return '';
    try {
      final base = baseUrl.split(',').first.trim();
      return Uri.parse(base).resolve(relative).toString();
    } catch (_) {
      return relative;
    }
  }

  /// 提取 `scheme://authority` 形式的基地址。
  static String? baseUrlOf(String? url) {
    if (url == null) return null;
    final jsIndex = url.toLowerCase().indexOf('@js:');
    final target = jsIndex >= 0 ? url.substring(0, jsIndex) : url;
    final lower = target.toLowerCase();
    if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
      return null;
    }
    try {
      final uri = Uri.parse(target);
      if (uri.host.isEmpty) return null;
      return '${target.substring(0, target.indexOf('://'))}://${uri.authority}';
    } catch (_) {
      return null;
    }
  }

  static bool isJsonString(String value) {
    final str = value.trim();
    return (str.startsWith('{') && str.endsWith('}')) ||
        (str.startsWith('[') && str.endsWith(']'));
  }

  static bool isXmlString(String value) {
    final str = value.trim();
    return str.startsWith('<') && str.endsWith('>');
  }

  /// 获取用于 Cookie 隔离的二级域名，失败时返回 host 或原 URL。
  static String subDomain(String url) {
    final base = baseUrlOf(url);
    if (base == null) return url;
    try {
      final host = Uri.parse(base).host;
      if (host.isEmpty) return base;
      if (_ipPattern.hasMatch(host) || host == 'localhost') return host;
      final parts = host.split('.');
      if (parts.length <= 2) return host;
      final last = parts.last;
      final second = parts[parts.length - 2];
      if (last.length == 2 && _multiPartTlds.contains(second)) {
        return parts.sublist(parts.length - 3).join('.');
      }
      return parts.sublist(parts.length - 2).join('.');
    } catch (_) {
      return base;
    }
  }
}
