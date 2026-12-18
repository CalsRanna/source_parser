import 'dart:convert';
import 'dart:io';

import 'package:wick_engine/legado/interaction/legado_interaction_scope.dart';
import 'package:wick_engine/legado/js/legado_js_host.dart';
import 'package:wick_engine/legado/net/analyze_url.dart';
import 'package:wick_engine/legado/net/legado_http_client.dart';
import 'package:wick_engine/legado/net/url_utils.dart';
import 'package:wick_engine/legado/rule/js_runtime.dart';
import 'package:wick_engine/legado/webview/legado_web_view_runner.dart';

/// 交互式获取图片/文本验证码（`java.getVerificationCode`）。
typedef LegadoVerificationCodeHandler =
    Future<String?> Function(String url, LegadoJsHost host);

/// 把 JS 挂起的网络请求（`java.ajax`、`java.connect`、`java.get` 等）
/// 解析为 [LegadoResponse]，供重放器写入 [LegadoJsHost] 的响应记忆表。
class LegadoJsNetworkResolver {
  final LegadoHttpClient httpClient;

  final String header;
  final bool enabledCookieJar;
  final String sourceKey;
  final LegadoJsRuntime? jsRuntime;
  final Map<String, Object?> jsBindings;
  final String? userAgent;
  final LegadoWebViewRunner? webViewRunner;
  final LegadoVerificationCodeHandler? verificationCodeHandler;
  LegadoJsNetworkResolver({
    required this.httpClient,
    this.header = '',
    this.enabledCookieJar = true,
    this.sourceKey = '',
    this.jsRuntime,
    this.jsBindings = const {},
    this.userAgent,
    this.webViewRunner,
    this.verificationCodeHandler,
  });

  /// [host] 用于读取当前 `source` 绑定里的 headers / cookie 开关。
  Future<Map<String, Object?>> resolve(
    LegadoJsPendingRequest request,
    LegadoJsHost host,
  ) async {
    final sourceData = host.sourceData;
    final effectiveHeader = sourceData['header']?.toString() ?? header;
    final effectiveCookieJar = sourceData['enabledCookieJar'] is bool
        ? sourceData['enabledCookieJar'] as bool
        : enabledCookieJar;
    final effectiveSourceKey =
        sourceData['bookSourceUrl']?.toString() ?? sourceKey;
    try {
      switch (request.kind) {
        case 'ajax':
          return await _request(
            request.params['url']?.toString() ?? '',
            header: effectiveHeader,
            enabledCookieJar: effectiveCookieJar,
            sourceKey: effectiveSourceKey,
            timeout: _timeoutMs(request.params['timeout']),
            sourceData: sourceData,
          );
        case 'connect':
          return await _request(
            request.params['url']?.toString() ?? '',
            header: effectiveHeader,
            enabledCookieJar: effectiveCookieJar,
            sourceKey: effectiveSourceKey,
            extraHeaders: request.params['header'],
            timeout: _timeoutMs(request.params['timeout']),
            sourceData: sourceData,
          );
        case 'get':
        case 'head':
        case 'post':
          return await _request(
            request.params['url']?.toString() ?? '',
            header: '',
            enabledCookieJar: effectiveCookieJar,
            sourceKey: effectiveSourceKey,
            extraHeaders: request.params['headers'],
            timeout: _timeoutMs(request.params['timeout']),
            method: request.kind,
            body: request.params['body']?.toString(),
            sourceData: sourceData,
          );
        case 'webView':
        case 'browser':
          final scope = LegadoInteractionScope.current;
          if (request.kind == 'browser' && !scope.isInteractive) {
            scope.report(
              kind: LegadoInteractionKind.browser,
              sourceKey: effectiveSourceKey,
              sourceName: sourceData['bookSourceName']?.toString() ?? '',
              url: request.params['url']?.toString() ?? '',
            );
            return _errorData(
              request.params['url']?.toString() ?? '',
              '该书源需要登录或网页验证，已跳过交互式页面',
            );
          }
          return await _webView(request, sourceData);
        case 'downloadFile':
          return await _downloadFile(
            request,
            host,
            header: effectiveHeader,
            enabledCookieJar: effectiveCookieJar,
            sourceKey: effectiveSourceKey,
            sourceData: sourceData,
          );
        case 'importScript':
          return await _request(
            request.params['url']?.toString() ?? '',
            header: effectiveHeader,
            enabledCookieJar: effectiveCookieJar,
            sourceKey: effectiveSourceKey,
            sourceData: sourceData,
          );
        case 'jsoupRequest':
          final method = request.params['method']?.toString() ?? 'GET';
          return await _request(
            request.params['url']?.toString() ?? '',
            header: '',
            enabledCookieJar: effectiveCookieJar,
            sourceKey: effectiveSourceKey,
            extraHeaders: request.params['headers'],
            timeout: _timeoutMs(request.params['timeout']),
            method: method,
            body: request.params['body']?.toString(),
            customMethod: method,
            sourceData: sourceData,
          );
        case 'verificationCode':
          final checkScope = LegadoInteractionScope.current;
          if (!checkScope.isInteractive) {
            checkScope.report(
              kind: LegadoInteractionKind.captcha,
              sourceKey: effectiveSourceKey,
              sourceName: sourceData['bookSourceName']?.toString() ?? '',
              url: request.params['url']?.toString() ?? '',
            );
            return <String, Object?>{'code': ''};
          }
          final handler = verificationCodeHandler;
          if (handler == null) {
            return <String, Object?>{'code': ''};
          }
          final code = await handler(
            request.params['url']?.toString() ?? '',
            host,
          );
          return <String, Object?>{'code': code ?? ''};
        case 'socketConnect':
          final hostName = request.params['host']?.toString() ?? '';
          final portValue = request.params['port'];
          final port = portValue is num
              ? portValue.toInt()
              : int.tryParse(portValue?.toString() ?? '') ?? 0;
          final timeoutMs = _timeoutMs(request.params['timeout']) ?? 5000;
          try {
            final socket = await Socket.connect(
              hostName,
              port,
              timeout: Duration(milliseconds: timeoutMs),
            );
            socket.destroy();
            return <String, Object?>{'ok': true};
          } catch (error) {
            return <String, Object?>{'ok': false, 'error': error.toString()};
          }
        default:
          return _errorData(
            request.params['url']?.toString() ?? '',
            '不支持的 JS 网络请求类型: ${request.kind}',
          );
      }
    } catch (error) {
      if (request.kind == 'webView') rethrow;
      final errorData = _errorData(
        request.params['url']?.toString() ?? '',
        error.toString(),
      );
      if (request.kind == 'downloadFile' || request.kind == 'importScript') {
        errorData['error'] = error.toString();
      }
      return errorData;
    }
  }

  Future<Map<String, Object?>> _downloadFile(
    LegadoJsPendingRequest request,
    LegadoJsHost host, {
    String header = '',
    bool enabledCookieJar = true,
    String sourceKey = '',
    Map<String, Object?>? sourceData,
  }) async {
    final params = request.params;
    final rawUrl = params['url']?.toString() ?? '';
    final options = params['options']?.toString();
    var effectiveUrl = rawUrl;
    if (options != null &&
        options.trim().isNotEmpty &&
        !rawUrl.contains(',{')) {
      effectiveUrl = '$rawUrl,${options.trim()}';
    }
    final analyzeUrl = AnalyzeUrl(
      effectiveUrl,
      baseUrl: LegadoUrlUtils.baseUrlOf(sourceKey) ?? '',
      header: header,
      enabledCookieJar: enabledCookieJar,
      sourceKey: sourceKey,
      concurrentRate: sourceData?['concurrentRate']?.toString() ?? '',
      jsRuntime: jsRuntime,
      jsBindings: {if (sourceData != null) 'source': sourceData, ...jsBindings},
      userAgent: userAgent ?? AnalyzeUrl.defaultUserAgent,
    );
    _mergeHeaders(analyzeUrl, sourceData?['loginHeader']);
    final timeout = _timeoutMs(params['timeout']);
    if (timeout != null && timeout > 0) {
      analyzeUrl.timeout = Duration(milliseconds: timeout);
    }
    final response = await httpClient.request(analyzeUrl);
    if (!response.isSuccessful) {
      return {
        'url': response.url,
        'statusCode': response.statusCode,
        'error': '下载失败: HTTP ${response.statusCode}',
      };
    }
    final bytes = response.bytes ?? utf8.encode(response.body);
    final path = host.saveDownloadedBytes(rawUrl, bytes, options: options);
    return {
      'path': path,
      'url': response.url,
      'statusCode': response.statusCode,
    };
  }

  Map<String, String> _effectiveHeaders(
    Map<String, Object?> sourceData,
    String sourceKey,
  ) {
    final headers = <String, String>{};
    void merge(Object? raw) {
      if (raw is Map) {
        raw.forEach((key, value) {
          if (value != null) headers[key.toString()] = value.toString();
        });
        return;
      }
      final text = raw?.toString().trim() ?? '';
      if (text.isEmpty) return;
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            if (value != null) headers[key.toString()] = value.toString();
          });
        }
      } catch (_) {
        // 非 JSON 文本忽略。
      }
    }

    merge(sourceData['header']);
    merge(sourceData['loginHeader']);
    final hasUa = headers.keys.any((key) => key.toLowerCase() == 'user-agent');
    if (!hasUa) {
      headers['User-Agent'] = userAgent ?? AnalyzeUrl.defaultUserAgent;
    }
    final sourceEnabledCookieJar = sourceData['enabledCookieJar'] is bool
        ? sourceData['enabledCookieJar'] as bool
        : enabledCookieJar;
    if (sourceEnabledCookieJar && sourceKey.isNotEmpty) {
      final cookieKey = LegadoUrlUtils.baseUrlOf(sourceKey) != null
          ? LegadoUrlUtils.subDomain(sourceKey)
          : sourceKey;
      final existing = headers.entries
          .where((entry) => entry.key.toLowerCase() == 'cookie')
          .map((entry) => entry.value)
          .firstOrNull;
      final merged = httpClient.cookieStore?.merge(cookieKey, existing) ?? '';
      if (merged.isNotEmpty) headers['Cookie'] = merged;
    }
    return headers;
  }

  Map<String, Object?> _errorData(String url, String message) {
    return {
      'url': url,
      'statusCode': 0,
      'message': message,
      'body': message,
      'headers': <String, Object?>{},
      'callTimeMs': 0,
      'cookies': <String, String>{},
    };
  }

  Future<Map<String, Object?>> _request(
    String url, {
    String header = '',
    bool enabledCookieJar = true,
    String sourceKey = '',
    Object? extraHeaders,
    int? timeout,
    String method = 'ajax',
    String? body,
    String? customMethod,
    Map<String, Object?>? sourceData,
  }) async {
    final analyzeUrl = AnalyzeUrl(
      url,
      baseUrl: LegadoUrlUtils.baseUrlOf(sourceKey) ?? '',
      header: header,
      enabledCookieJar: enabledCookieJar,
      sourceKey: sourceKey,
      concurrentRate: sourceData?['concurrentRate']?.toString() ?? '',
      jsRuntime: jsRuntime,
      jsBindings: {if (sourceData != null) 'source': sourceData, ...jsBindings},
      userAgent: userAgent ?? AnalyzeUrl.defaultUserAgent,
    );
    _mergeHeaders(analyzeUrl, sourceData?['loginHeader']);
    _mergeHeaders(analyzeUrl, extraHeaders);
    if (timeout != null && timeout > 0) {
      analyzeUrl.timeout = Duration(milliseconds: timeout);
    }
    final lowerMethod = method.toLowerCase();
    if (lowerMethod == 'head') {
      analyzeUrl.method = LegadoRequestMethod.head;
    } else if (lowerMethod == 'post') {
      analyzeUrl.method = LegadoRequestMethod.post;
      analyzeUrl.body = body ?? '';
      if (!_hasHeader(analyzeUrl.headerMap, 'content-type')) {
        analyzeUrl.headerMap['Content-Type'] =
            'application/x-www-form-urlencoded; charset=UTF-8';
      }
    } else if (body != null && body.isNotEmpty) {
      analyzeUrl.body = body;
    }
    if (customMethod != null && customMethod.trim().isNotEmpty) {
      analyzeUrl.customMethod = customMethod.trim().toUpperCase();
    }
    final response = await httpClient.request(analyzeUrl);
    return _responseData(response);
  }

  Map<String, Object?> _responseData(LegadoResponse response) {
    final headers = <String, Object?>{};
    response.headers.forEach((key, value) {
      headers[key] = List<String>.from(value);
    });
    return {
      'url': response.url,
      'statusCode': response.statusCode,
      'message': '',
      'body': response.body,
      'headers': headers,
      'callTimeMs': response.callTimeMs,
      'cookies': <String, String>{},
    };
  }

  Future<Map<String, Object?>> _webView(
    LegadoJsPendingRequest request,
    Map<String, Object?> sourceData,
  ) async {
    final params = request.params;
    final url = params['url']?.toString() ?? '';
    final runner = webViewRunner;
    if (runner == null) {
      throw LegadoWebViewUnsupportedException(url);
    }
    final sourceKey = sourceData['bookSourceUrl']?.toString() ?? '';
    final isRule = params['isRule'] == true;
    final headers = _effectiveHeaders(sourceData, sourceKey);
    final extraHeaders = params['headers'];
    if (extraHeaders is Map) {
      extraHeaders.forEach((key, value) {
        if (value != null) {
          _setHeader(headers, key.toString(), value.toString());
        }
      });
    }
    var html = params['html']?.toString() ?? '';
    if (html.isEmpty && url.toLowerCase().startsWith('data:text/html')) {
      final comma = url.indexOf(',');
      if (comma > 0) {
        final meta = url.substring(0, comma).toLowerCase();
        final payload = url.substring(comma + 1);
        try {
          html = meta.contains(';base64')
              ? utf8.decode(base64.decode(payload))
              : Uri.decodeComponent(payload);
        } catch (_) {
          // 非法 data URL 时保留原值。
        }
      }
    }
    final rawMethod = params['method']?.toString().trim().toUpperCase() ?? '';
    final method = rawMethod.isEmpty ? 'GET' : rawMethod;
    final rawBody = params['body'];
    List<int>? bodyBytes;
    if (rawBody is List) {
      bodyBytes = rawBody
          .map((item) => item is num ? item.toInt() & 0xFF : 0)
          .toList();
    } else if (rawBody != null && rawBody.toString().isNotEmpty) {
      bodyBytes = utf8.encode(rawBody.toString());
    }
    final result = await runner.load(
      LegadoWebViewRequest(
        url: url,
        title: params['title']?.toString() ?? '',
        html: html,
        method: method,
        body: bodyBytes,
        headers: headers,
        javaScript: params['javaScript']?.toString(),
        result: isRule ? params['result']?.toString() : null,
        source: isRule ? sourceData : null,
        tag: sourceKey,
        isRule: isRule,
        cacheFirst: params['cacheFirst'] == true,
        sourceRegex: params['sourceRegex']?.toString(),
        overrideUrlRegex: params['overrideUrlRegex']?.toString(),
        delayMs: _timeoutMs(params['delayMs']) ?? 0,
        timeoutMs: _timeoutMs(params['timeout']),
        interactive: request.kind == 'browser',
      ),
    );
    final responseHeaders = <String, Object?>{};
    result.headers.forEach((key, value) {
      responseHeaders[key] = List<String>.from(value);
    });
    final savedCookies = <String, String>{};
    final cookieStore = httpClient.cookieStore;
    if (cookieStore != null) {
      final key = sourceData['bookSourceUrl']?.toString() ?? sourceKey;
      final cookieKey = key.isEmpty
          ? ''
          : (LegadoUrlUtils.baseUrlOf(key) != null
                ? LegadoUrlUtils.subDomain(key)
                : key);
      if (cookieKey.isNotEmpty) {
        result.cookies.forEach((name, value) {
          if (name.trim().isNotEmpty) {
            cookieStore.setCookie(cookieKey, name.trim(), value);
            savedCookies[name.trim()] = value;
          }
        });
        final setCookies = <String>[];
        result.headers.forEach((key, values) {
          if (key.toLowerCase() == 'set-cookie') {
            setCookies.addAll(values);
          }
        });
        if (setCookies.isNotEmpty) {
          cookieStore.saveFromHeaders(cookieKey, setCookies);
        }
      }
    }
    if (savedCookies.isEmpty && result.cookies.isNotEmpty) {
      savedCookies.addAll(result.cookies);
    }
    return {
      'url': result.url.isEmpty ? url : result.url,
      'statusCode': result.statusCode,
      'message': '',
      'body': result.body,
      'headers': responseHeaders,
      'callTimeMs': result.callTimeMs,
      'cookies': savedCookies,
    };
  }

  static bool _hasHeader(Map<String, String> headers, String name) {
    final lower = name.toLowerCase();
    return headers.keys.any((key) => key.toLowerCase() == lower);
  }

  static void _mergeHeaders(AnalyzeUrl analyzeUrl, Object? raw) {
    if (raw == null) return;
    Map<String, String>? map;
    if (raw is Map) {
      map = {};
      raw.forEach((key, value) {
        if (value != null) map![key.toString()] = value.toString();
      });
      if (map.containsKey('__raw__')) {
        map = _parseRawHeaders(map['__raw__']!);
      }
    } else if (raw is String && raw.trim().isNotEmpty) {
      final text = raw.trim();
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map) {
          map = decoded.map(
            (key, value) => MapEntry(key.toString(), value.toString()),
          );
        }
      } catch (_) {
        map = _parseRawHeaders(text);
      }
    }
    if (map == null) return;
    map.forEach((key, value) {
      _setHeader(analyzeUrl.headerMap, key, value);
    });
  }

  static Map<String, String> _parseRawHeaders(String raw) {
    final result = <String, String>{};
    for (final line in raw.split(RegExp(r'\r?\n'))) {
      final index = line.indexOf(':');
      if (index <= 0) continue;
      final name = line.substring(0, index).trim();
      final value = line.substring(index + 1).trim();
      if (name.isNotEmpty) result[name] = value;
    }
    return result;
  }

  static void _setHeader(
    Map<String, String> headers,
    String name,
    String value,
  ) {
    final lower = name.toLowerCase();
    final existing = headers.keys
        .where((key) => key.toLowerCase() == lower)
        .toList();
    for (final key in existing) {
      if (key != name) headers.remove(key);
    }
    headers[name] = value;
  }

  static int? _timeoutMs(Object? raw) {
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw);
    return null;
  }
}
