import 'dart:convert';

import 'package:charset/charset.dart';
import 'package:wick_engine/legado/net/url_utils.dart';
import 'package:wick_engine/legado/rule/expression_js_runtime.dart';
import 'package:wick_engine/legado/rule/js_runtime.dart';
import 'package:wick_engine/legado/rule/rule_analyzer.dart';

/// Legado 搜索/请求 URL 的解析器（对应 `AnalyzeUrl`）。
///
/// 负责执行 URL 中的 `@js:` / `<js>` / `{{}}`、`<a,b>` 页码模板、拆分 URL
/// 末尾的 JSON 选项、合并书源 headers、补全相对地址，以及处理查询参数和
/// 表单参数的编码。
class AnalyzeUrl {
  static const defaultUserAgent =
      'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';

  static final _paramPattern = RegExp(r'\s*,\s*(?=\{)');

  static final _pagePattern = RegExp(r'<(.*?)>');
  // ---------------------------------------------------------------------------
  // 参数编码
  // ---------------------------------------------------------------------------

  static const _queryAllowedRunes = r"!$&()*+,-./:;=?@[\]^_`{|}~";

  static const _rfc3986KeptRunes = r"!$%&()*+,/:;=?@[\]^_`{|}";
  final String? key;
  final int? page;
  final bool enabledCookieJar;
  final String sourceKey;

  /// 书源级请求限流配置（`concurrentRate`）。
  final String concurrentRate;
  final LegadoJsRuntime jsRuntime;
  final Map<String, Object?> jsBindings;
  final Map<String, String> extraParams;
  final String userAgent;

  final String jsLib;
  String baseUrl;
  String ruleUrl = '';
  String url = '';
  String urlNoQuery = '';
  String? encodedQuery;
  String? encodedForm;
  String? body;
  String? charset;
  String? type;
  String? webJs;
  String? sourceRegex;
  String? bodyJs;
  String? dnsIp;
  int retry = 0;
  bool useWebView = false;
  bool? followRedirects;
  Duration? timeout;
  int webViewDelayTime = 0;
  int? serverID;

  LegadoRequestMethod method = LegadoRequestMethod.get;

  /// 非 GET/POST/HEAD 的自定义 HTTP 方法（如 `DELETE`），为空时使用 [method]。
  String? customMethod;
  LegadoUrlOption? option;
  final Map<String, String> headerMap = {};

  String domain = '';

  AnalyzeUrl(
    String rawUrl, {
    this.key,
    this.page,
    String baseUrl = '',
    String header = '',
    this.enabledCookieJar = true,
    this.sourceKey = '',
    this.concurrentRate = '',
    LegadoJsRuntime? jsRuntime,
    Map<String, Object?> jsBindings = const {},
    Map<String, String> extraParams = const {},
    this.userAgent = defaultUserAgent,
    this.jsLib = '',
  }) : baseUrl = _stripUrlOptions(baseUrl),
       jsRuntime = jsRuntime ?? const LegadoExpressionJsRuntime(),
       jsBindings = Map<String, Object?>.from(jsBindings),
       extraParams = Map<String, String>.from(extraParams) {
    _parseSourceHeader(header);
    _initUrl(rawUrl);
  }

  /// Cookie 存储使用的 key。
  String get cookieKey {
    if (sourceKey.isNotEmpty) {
      final sourceDomain = LegadoUrlUtils.baseUrlOf(sourceKey);
      return sourceDomain != null
          ? LegadoUrlUtils.subDomain(sourceKey)
          : sourceKey;
    }
    return domain;
  }

  /// 实际发送 HTTP 请求时使用的方法（POST / GET / HEAD）。
  LegadoRequestMethod get httpMethod => method;

  /// 实际请求的 URL（GET/HEAD 已拼回编码后的查询串）。
  String get requestUrl {
    if (method == LegadoRequestMethod.post) return urlNoQuery;
    if (encodedQuery != null && encodedQuery!.isNotEmpty) {
      return '$urlNoQuery?$encodedQuery';
    }
    return urlNoQuery;
  }

  /// 执行 URL 相关脚本（供 `bodyJs` 等后续处理复用）。
  Object? evalJS(String script, [Object? result]) => _evalJS(script, result);

  void _analyzeJs() {
    final jsPattern = RegExp(
      r'<js>([\w\W]*?)</js>|@js:([\w\W]*)',
      caseSensitive: false,
    );
    var start = 0;
    var result = ruleUrl;
    for (final matcher in jsPattern.allMatches(ruleUrl)) {
      if (matcher.start > start) {
        final segment = ruleUrl.substring(start, matcher.start).trim();
        if (segment.isNotEmpty) {
          result = segment.replaceAll('@result', result);
        }
      }
      final script = matcher.group(2) ?? matcher.group(1) ?? '';
      result = (_evalJS(script, result) ?? '').toString();
      start = matcher.end;
    }
    if (ruleUrl.length > start) {
      final segment = ruleUrl.substring(start).trim();
      if (segment.isNotEmpty) {
        result = segment.replaceAll('@result', result);
      }
    }
    ruleUrl = result;
  }

  void _analyzeUrl() {
    final urlMatcher = _paramPattern.firstMatch(ruleUrl);
    final urlNoOption = urlMatcher != null
        ? ruleUrl.substring(0, urlMatcher.start)
        : ruleUrl;
    url = LegadoUrlUtils.absoluteUrl(baseUrl, urlNoOption);
    final parsedBase = LegadoUrlUtils.baseUrlOf(url);
    if (parsedBase != null) baseUrl = parsedBase;

    if (urlMatcher != null) {
      final optionStr = ruleUrl.substring(urlMatcher.end);
      Map<String, dynamic>? optionJson;
      try {
        final decoded = jsonDecode(optionStr);
        if (decoded is Map) {
          optionJson = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        // 选项 JSON 损坏时按普通 URL 处理。
      }
      final parsedOption = optionJson == null
          ? null
          : LegadoUrlOption.fromJson(optionJson);
      if (parsedOption != null) {
        option = parsedOption;
        final optionMethod = parsedOption.method;
        if (optionMethod != null) {
          final upperMethod = optionMethod.trim().toUpperCase();
          switch (upperMethod) {
            case 'POST':
              method = LegadoRequestMethod.post;
            case 'HEAD':
              method = LegadoRequestMethod.head;
            default:
              method = LegadoRequestMethod.get;
              if (upperMethod.isNotEmpty && upperMethod != 'GET') {
                customMethod = upperMethod;
              }
          }
        }
        parsedOption.headers?.forEach((k, v) => _setHeader(k, v));
        if (parsedOption.body != null) body = parsedOption.body;
        type = parsedOption.type;
        charset = parsedOption.charset;
        retry = parsedOption.retry;
        useWebView = parsedOption.useWebView;
        webJs = parsedOption.webJs;
        bodyJs = parsedOption.bodyJs;
        timeout = parsedOption.timeout;
        followRedirects = parsedOption.followRedirects;
        dnsIp = parsedOption.dnsIp;
        webViewDelayTime = parsedOption.webViewDelayTime;
        serverID = parsedOption.serverID;
        final jsStr = parsedOption.js;
        if (jsStr != null && jsStr.trim().isNotEmpty) {
          final jsResult = _evalJS(jsStr, url);
          if (jsResult != null) url = jsResult.toString();
        }
      }
    }

    urlNoQuery = url;
    if (method == LegadoRequestMethod.post) {
      final currentBody = body;
      if (currentBody != null &&
          !LegadoUrlUtils.isJsonString(currentBody) &&
          !LegadoUrlUtils.isXmlString(currentBody) &&
          (_getHeader('content-type') ?? '').isEmpty) {
        encodedForm = _encodeParams(currentBody, charset, isQuery: false);
      }
    } else {
      final pos = url.indexOf('?');
      if (pos != -1) {
        encodedQuery = _encodeParams(
          url.substring(pos + 1),
          charset,
          isQuery: true,
        );
        urlNoQuery = url.substring(0, pos);
      }
    }
  }

  Object? _evalJS(String script, [Object? result]) {
    if (jsLib.trim().isNotEmpty && jsRuntime is LegadoJsLibraryBindable) {
      (jsRuntime as LegadoJsLibraryBindable).ensureJsLibrary(jsLib, {
        if (jsBindings['source'] != null) 'source': jsBindings['source'],
      });
    }
    final bindings = <String, Object?>{
      'baseUrl': baseUrl,
      'key': key,
      'searchKey': key,
      'page': page,
      'searchPage': page,
      ...jsBindings,
    };
    extraParams.forEach((name, value) {
      bindings[name] = name == 'page' ? (int.tryParse(value) ?? value) : value;
    });
    bindings['result'] = result;
    return jsRuntime.evaluate(script, bindings);
  }

  String? _findHeaderKey(String key) {
    final lower = key.toLowerCase();
    for (final existing in headerMap.keys) {
      if (existing.toLowerCase() == lower) return existing;
    }
    return null;
  }

  String? _getHeader(String key) {
    final existing = _findHeaderKey(key);
    return existing == null ? null : headerMap[existing];
  }

  bool _hasHeader(String key) => _findHeaderKey(key) != null;

  void _initUrl(String rawUrl) {
    ruleUrl = rawUrl;
    _analyzeJs();
    _replaceKeyPageJs();
    _analyzeUrl();
    final sourceDomain = LegadoUrlUtils.baseUrlOf(sourceKey);
    if (sourceDomain != null) {
      domain = LegadoUrlUtils.subDomain(sourceKey);
    } else {
      domain = LegadoUrlUtils.subDomain(url);
    }
  }

  void _parseSourceHeader(String header) {
    final text = header.trim();
    if (text.isNotEmpty) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map) {
          decoded.forEach((k, v) {
            if (v != null) _setHeader(k.toString(), v.toString());
          });
        }
      } catch (_) {
        // 书源 header 不是合法 JSON 时忽略，沿用默认 UA。
      }
    }
    if (!_hasHeader('user-agent')) {
      _setHeader('User-Agent', userAgent);
    }
  }

  void _replaceKeyPageJs() {
    if (ruleUrl.contains('{{') && ruleUrl.contains('}}')) {
      final analyzer = RuleAnalyzer(ruleUrl);
      final replaced = analyzer.innerRuleBetween('{{', '}}', (inner) {
        final jsEval = _evalJS(inner);
        return _jsResultToString(jsEval);
      });
      if (replaced.isNotEmpty) ruleUrl = replaced;
    }
    final currentPage = page;
    if (currentPage != null) {
      for (final matcher in _pagePattern.allMatches(ruleUrl).toList()) {
        final pages = matcher.group(1)!.split(',');
        final replacement = currentPage < pages.length
            ? pages[currentPage - 1].trim()
            : pages.last.trim();
        ruleUrl = ruleUrl.replaceAll(matcher.group(0)!, replacement);
      }
    }
  }

  void _setHeader(String key, String value) {
    final existing = _findHeaderKey(key);
    if (existing != null && existing != key) {
      headerMap.remove(existing);
    }
    headerMap[key] = value;
  }

  static String _appendEncoded(String value, _CharsetSpec spec) {
    if (spec.checkEncoded && _encodedForm(value)) return value;
    if (spec.encoding == null) return _escape(value);
    return _urlEncoderEncode(value, spec.encoding!);
  }

  static bool _encodedForm(String str) {
    var i = 0;
    while (i < str.length) {
      final unit = str.codeUnitAt(i);
      if (unit < 128 && _isFormAllowed(unit)) {
        i++;
        continue;
      }
      if (unit == 0x25 && i + 2 < str.length) {
        final c1 = str[i + 1];
        final c2 = str[i + 2];
        if (_isHex(c1) && _isHex(c2)) {
          i += 3;
          continue;
        }
      }
      return false;
    }
    return true;
  }

  static bool _encodedQuery(String str) {
    var i = 0;
    while (i < str.length) {
      final unit = str.codeUnitAt(i);
      if (unit < 128 && _isQueryAllowed(unit)) {
        i++;
        continue;
      }
      if (unit == 0x25 && i + 2 < str.length) {
        final c1 = str[i + 1];
        final c2 = str[i + 2];
        if (_isHex(c1) && _isHex(c2)) {
          i += 3;
          continue;
        }
      }
      return false;
    }
    return true;
  }

  static String _encodeParams(
    String params,
    String? charsetOption, {
    required bool isQuery,
  }) {
    final spec = _resolveCharsetStatic(charsetOption);
    if (isQuery && spec.encoding != null) {
      if (_encodedQuery(params)) return params;
      return _encodeQueryChars(params, spec.encoding!);
    }

    final len = params.length;
    final sb = StringBuffer();
    var pos = 0;
    while (pos <= len) {
      if (sb.isNotEmpty) sb.write('&');
      var ampOffset = params.indexOf('&', pos);
      if (ampOffset == -1) ampOffset = len;
      final eqOffset = params.indexOf('=', pos);
      final String key;
      final String? value;
      if (eqOffset == -1 || eqOffset > ampOffset) {
        key = params.substring(pos, ampOffset);
        value = null;
      } else {
        key = params.substring(pos, eqOffset);
        value = params.substring(eqOffset + 1, ampOffset);
      }
      sb.write(_appendEncoded(key, spec));
      if (value != null) {
        sb.write('=');
        sb.write(_appendEncoded(value, spec));
      }
      pos = ampOffset + 1;
    }
    return sb.toString();
  }

  static String _encodeQueryChars(String query, Encoding encoding) {
    final sb = StringBuffer();
    for (final rune in query.runes) {
      final char = String.fromCharCode(rune);
      final kept =
          (rune < 128 &&
              (_isAlnum(rune) ||
                  '-._~'.contains(char) ||
                  _rfc3986KeptRunes.contains(char))) ||
          char == '.';
      if (kept) {
        sb.write(char);
      } else {
        sb.write(_percentEncodeRune(char, encoding));
      }
    }
    return sb.toString();
  }

  static String _escape(String src) {
    final sb = StringBuffer();
    for (final unit in src.codeUnits) {
      if (_isAlnum(unit)) {
        sb.writeCharCode(unit);
        continue;
      }
      final hex = unit.toRadixString(16);
      if (unit < 16) {
        sb.write('%0$hex');
      } else if (unit < 256) {
        sb.write('%$hex');
      } else {
        sb.write('%u$hex');
      }
    }
    return sb.toString();
  }

  static bool _isAlnum(int unit) {
    return (unit >= 0x30 && unit <= 0x39) ||
        (unit >= 0x41 && unit <= 0x5a) ||
        (unit >= 0x61 && unit <= 0x7a);
  }

  static bool _isFormAllowed(int unit) {
    if (_isAlnum(unit)) return true;
    final char = String.fromCharCode(unit);
    return char == '*' || char == '-' || char == '.' || char == '_';
  }

  static bool _isHex(String c) {
    final unit = c.codeUnitAt(0);
    return (unit >= 0x30 && unit <= 0x39) ||
        (unit >= 0x41 && unit <= 0x46) ||
        (unit >= 0x61 && unit <= 0x66);
  }

  static bool _isQueryAllowed(int unit) {
    return _isAlnum(unit) ||
        _queryAllowedRunes.contains(String.fromCharCode(unit));
  }

  static String _jsResultToString(Object? value) {
    if (value == null) return '';
    if (value is String) return value;
    if (value is double &&
        value.isFinite &&
        value == value.truncateToDouble()) {
      return value.toInt().toString();
    }
    return value.toString();
  }

  static String _percentByte(int byte) {
    return '%${byte.toRadixString(16).padLeft(2, '0').toUpperCase()}';
  }

  static String _percentEncodeRune(String char, Encoding encoding) {
    final sb = StringBuffer();
    for (final byte in encoding.encode(char)) {
      sb.write(_percentByte(byte));
    }
    return sb.toString();
  }

  static _CharsetSpec _resolveCharsetStatic(String? charsetOption) {
    if (charsetOption == null || charsetOption.isEmpty) {
      return _CharsetSpec(checkEncoded: true, encoding: utf8);
    }
    if (charsetOption == 'escape') {
      return const _CharsetSpec(checkEncoded: false, encoding: null);
    }
    return _CharsetSpec(
      checkEncoded: false,
      encoding: Charset.getByName(charsetOption, utf8),
    );
  }

  static String _stripUrlOptions(String url) {
    final matcher = _paramPattern.firstMatch(url);
    if (matcher == null) return url;
    return url.substring(0, matcher.start);
  }

  static String _urlEncoderEncode(String value, Encoding encoding) {
    final sb = StringBuffer();
    for (final byte in encoding.encode(value)) {
      if (byte < 128 && _isFormAllowed(byte)) {
        sb.writeCharCode(byte);
      } else if (byte == 0x20) {
        sb.write('+');
      } else {
        sb.write(_percentByte(byte));
      }
    }
    return sb.toString();
  }
}

enum LegadoRequestMethod { get, post, head }

/// URL 后附带的 JSON 请求选项（对应 Legado `AnalyzeUrl.UrlOption`）。
class LegadoUrlOption {
  String? method;
  String? charset;
  Map<String, String>? headers;
  String? body;
  String? origin;
  int retry = 0;
  String? type;
  bool useWebView = false;
  String? webJs;
  Duration? timeout;
  bool? followRedirects;
  String? dnsIp;
  String? js;
  String? bodyJs;
  int webViewDelayTime = 0;
  int? serverID;

  LegadoUrlOption();

  factory LegadoUrlOption.fromJson(Map<String, dynamic> json) {
    final option = LegadoUrlOption();
    if (json['method'] is String &&
        (json['method'] as String).trim().isNotEmpty) {
      option.method = json['method'].toString();
    }
    if (json['charset'] is String &&
        (json['charset'] as String).trim().isNotEmpty) {
      option.charset = json['charset'].toString().trim();
    }
    final headers = json['headers'] ?? json['header'];
    if (headers is Map) {
      option.headers = headers.map(
        (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
      );
    } else if (headers is String && headers.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(headers);
        if (decoded is Map) {
          option.headers = decoded.map(
            (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
          );
        }
      } catch (_) {
        // 忽略无法解析的 headers。
      }
    }
    final body = json['body'];
    if (body is String) {
      if (body.trim().isNotEmpty) option.body = body;
    } else if (body is Map || body is List) {
      option.body = jsonEncode(body);
    } else if (body != null) {
      option.body = body.toString();
    }
    option.origin = json['origin']?.toString();
    option.retry = _asInt(json['retry']) ?? 0;
    option.type = json['type']?.toString();
    option.useWebView = _asBool(json['webView']) ?? false;
    option.webJs = json['webJs']?.toString();
    option.timeout = _parseTimeout(json['timeout']);
    option.followRedirects = _asBool(json['followRedirects']);
    option.dnsIp = (json['dnsIp'] ?? json['resolveIp'])?.toString();
    option.js = json['js']?.toString();
    option.bodyJs = json['bodyJs']?.toString();
    option.webViewDelayTime = _asInt(json['webViewDelayTime']) ?? 0;
    option.serverID = _asInt(json['serverID']);
    return option;
  }

  static bool? _asBool(Object? value) {
    if (value == null) return null;
    if (value is bool) return value;
    if (value is num) return value != 0;
    final text = value.toString().trim().toLowerCase();
    if (text == 'true' || text == '1') return true;
    if (text == 'false' || text == '0') return false;
    return null;
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static Duration? _parseTimeout(Object? value) {
    if (value == null) return null;
    if (value is num) return Duration(milliseconds: value.toInt());
    final text = value.toString().trim();
    if (text.isEmpty) return null;
    final ms = int.tryParse(text);
    if (ms != null) return Duration(milliseconds: ms);
    final match = RegExp(
      r'^(\d+(?:\.\d+)?)\s*s$',
      caseSensitive: false,
    ).firstMatch(text);
    if (match != null) {
      return Duration(
        milliseconds: (double.parse(match.group(1)!) * 1000).round(),
      );
    }
    return null;
  }
}

class _CharsetSpec {
  final bool checkEncoded;
  final Encoding? encoding;

  const _CharsetSpec({required this.checkEncoded, required this.encoding});
}
