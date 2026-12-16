import 'dart:convert';

import 'package:source_parser/legado/js/legado_js_host.dart';
import 'package:source_parser/legado/net/analyze_url.dart';
import 'package:source_parser/legado/net/legado_http_client.dart';
import 'package:source_parser/legado/net/url_utils.dart';
import 'package:source_parser/legado/rule/js_runtime.dart';

/// 把 JS 挂起的网络请求（`java.ajax`、`java.connect`、`java.get` 等）
/// 解析为 [LegadoResponse]，供重放器写入 [LegadoJsHost] 的响应记忆表。
class LegadoJsNetworkResolver {
  LegadoJsNetworkResolver({
    required this.httpClient,
    this.header = '',
    this.enabledCookieJar = true,
    this.sourceKey = '',
    this.jsRuntime,
    this.jsBindings = const {},
    this.userAgent,
  });

  final LegadoHttpClient httpClient;
  final String header;
  final bool enabledCookieJar;
  final String sourceKey;
  final LegadoJsRuntime? jsRuntime;
  final Map<String, Object?> jsBindings;
  final String? userAgent;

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
        default:
          return _errorData(
            request.params['url']?.toString() ?? '',
            '不支持的 JS 网络请求类型: ${request.kind}',
          );
      }
    } catch (error) {
      return _errorData(
        request.params['url']?.toString() ?? '',
        error.toString(),
      );
    }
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
    Map<String, Object?>? sourceData,
  }) async {
    final analyzeUrl = AnalyzeUrl(
      url,
      baseUrl: LegadoUrlUtils.baseUrlOf(sourceKey) ?? '',
      header: header,
      enabledCookieJar: enabledCookieJar,
      sourceKey: sourceKey,
      jsRuntime: jsRuntime,
      jsBindings: {
        if (sourceData != null) 'source': sourceData,
        ...jsBindings,
      },
      userAgent: userAgent ?? AnalyzeUrl.defaultUserAgent,
    );
    _mergeHeaders(analyzeUrl, extraHeaders);
    if (timeout != null && timeout > 0) {
      analyzeUrl.timeout = Duration(milliseconds: timeout);
    }
    if (method == 'head') {
      analyzeUrl.method = LegadoRequestMethod.head;
    } else if (method == 'post') {
      analyzeUrl.method = LegadoRequestMethod.post;
      analyzeUrl.body = body ?? '';
      if (!_hasHeader(analyzeUrl.headerMap, 'content-type')) {
        analyzeUrl.headerMap['Content-Type'] =
            'application/x-www-form-urlencoded; charset=UTF-8';
      }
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

  static int? _timeoutMs(Object? raw) {
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw);
    return null;
  }

  static bool _hasHeader(Map<String, String> headers, String name) {
    final lower = name.toLowerCase();
    return headers.keys.any((key) => key.toLowerCase() == lower);
  }

  static void _setHeader(
      Map<String, String> headers, String name, String value) {
    final lower = name.toLowerCase();
    final existing =
        headers.keys.where((key) => key.toLowerCase() == lower).toList();
    for (final key in existing) {
      if (key != name) headers.remove(key);
    }
    headers[name] = value;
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
}
