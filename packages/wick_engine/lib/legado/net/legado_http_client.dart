import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:wick_engine/legado/net/analyze_url.dart';
import 'package:wick_engine/legado/net/charset_detector.dart';
import 'package:wick_engine/legado/net/cookie_store.dart';
import 'package:wick_engine/legado/net/legado_rate_limiter.dart';
import 'package:wick_engine/legado/webview/legado_web_view_runner.dart';

/// 可注入的 WebView 抓取器（P5 阶段实现）。
typedef LegadoWebViewFetcher = Future<LegadoResponse> Function(AnalyzeUrl url);

/// Legado 书源请求客户端。
///
/// 负责：header 合并下发、Cookie 读写、POST 表单 / JSON / 原始 body 发送、
/// 响应编码探测、重试、`type` 十六进制输出、`bodyJs` 二次处理，以及按
/// 方法 + URL + headers + body 为 key 的缓存（POST、带 Cookie/Authorization
/// 的请求默认不缓存）。
class LegadoHttpClient {
  final Dio _dio;

  final LegadoCookieStore? cookieStore;
  final Directory? cacheDirectory;
  final Duration? cacheDuration;
  final LegadoWebViewFetcher? webViewFetcher;
  final LegadoWebViewRunner? webViewRunner;
  final LegadoRequestRateLimiter rateLimiter;
  final Map<String, _CacheEntry> _memoryCache = {};

  LegadoHttpClient({
    Dio? dio,
    this.cookieStore,
    this.cacheDirectory,
    this.cacheDuration = const Duration(hours: 4),
    this.webViewFetcher,
    this.webViewRunner,
    LegadoRequestRateLimiter? rateLimiter,
  }) : rateLimiter = rateLimiter ?? LegadoRequestRateLimiter(),
       _dio =
           dio ??
           Dio(
             BaseOptions(
               responseType: ResponseType.bytes,
               validateStatus: (_) => true,
             ),
           );

  /// 清空缓存。
  Future<void> clearCache() async {
    _memoryCache.clear();
    final dir = cacheDirectory;
    if (dir == null) return;
    try {
      final cacheDir = Directory(p.join(dir.path, 'legado_http'));
      if (await cacheDir.exists()) await cacheDir.delete(recursive: true);
    } catch (_) {
      // 忽略清理失败。
    }
  }

  /// 发送请求。
  ///
  /// [useCache] 为 true 且 [reacquire] 为 false 时，GET 请求会先读缓存。
  Future<LegadoResponse> request(
    AnalyzeUrl analyzeUrl, {
    bool useCache = false,
    bool reacquire = false,
  }) async {
    if (analyzeUrl.useWebView) {
      final fetcher = webViewFetcher;
      if (fetcher != null) {
        final response = await fetcher(analyzeUrl);
        _saveResponseCookies(analyzeUrl, response);
        return response;
      }
      final runner = webViewRunner;
      if (runner != null) {
        return _requestWebView(
          analyzeUrl,
          runner,
          useCache: useCache,
          reacquire: reacquire,
        );
      }
      throw LegadoWebViewUnsupportedException(analyzeUrl.requestUrl);
    }
    return _requestHttp(analyzeUrl, useCache: useCache, reacquire: reacquire);
  }

  Future<void> _acquireRateLimit(AnalyzeUrl analyzeUrl) {
    if (analyzeUrl.concurrentRate.trim().isEmpty) return Future<void>.value();
    final key = analyzeUrl.sourceKey.isNotEmpty
        ? analyzeUrl.sourceKey
        : analyzeUrl.cookieKey;
    return rateLimiter.acquire(key, analyzeUrl.concurrentRate);
  }

  List<int>? _buildBodyBytes(
    AnalyzeUrl analyzeUrl,
    LegadoRequestMethod method,
    Map<String, String> headers, {
    String? methodName,
  }) {
    final effectiveMethod = methodName ?? _methodName(method);
    final hasBody =
        analyzeUrl.body != null && analyzeUrl.body!.trim().isNotEmpty;
    final isPost =
        method == LegadoRequestMethod.post ||
        effectiveMethod == 'POST' ||
        effectiveMethod == 'PUT' ||
        effectiveMethod == 'PATCH' ||
        (effectiveMethod == 'DELETE' && hasBody);
    if (!isPost) return null;
    final encodedForm = analyzeUrl.encodedForm;
    final body = analyzeUrl.body;
    if (effectiveMethod != 'POST' && (body == null || body.trim().isEmpty)) {
      return null;
    }
    final useForm =
        (encodedForm != null && encodedForm.isNotEmpty) ||
        body == null ||
        body.trim().isEmpty;
    if (useForm) {
      if ((_getHeader(headers, 'content-type') ?? '').isEmpty) {
        _setHeader(
          headers,
          'Content-Type',
          'application/x-www-form-urlencoded',
        );
      }
      return utf8.encode(encodedForm ?? '');
    }
    final contentType = _getHeader(headers, 'content-type');
    if (contentType != null && contentType.isNotEmpty) {
      final charsetName = LegadoCharsetDetector.charsetFromContentType(
        contentType,
      );
      return LegadoCharsetDetector.encode(body, charsetName);
    }
    _setHeader(headers, 'Content-Type', 'application/json');
    return utf8.encode(body);
  }

  Future<LegadoResponse> _buildResponse(
    AnalyzeUrl analyzeUrl,
    Response<Object?> response,
    int callTimeMs,
  ) async {
    final data = response.data;
    final bytes = data is Uint8List
        ? data.toList()
        : (data is List<int>
              ? data
              : (data is String ? utf8.encode(data) : const <int>[]));

    final headers = <String, List<String>>{};
    response.headers.map.forEach((key, value) {
      headers[key] = List<String>.from(value);
    });
    final contentType = _findResponseHeader(headers, 'content-type');

    var body = LegadoCharsetDetector.decode(
      bytes,
      explicitCharset: analyzeUrl.charset,
      contentType: contentType,
    );

    final bodyJs = analyzeUrl.bodyJs;
    if (bodyJs != null && bodyJs.trim().isNotEmpty) {
      final transformed = analyzeUrl.evalJS(bodyJs, body);
      body = transformed?.toString() ?? '';
    }
    if (analyzeUrl.type != null && analyzeUrl.type!.trim().isNotEmpty) {
      body = _hexEncode(bytes);
    }

    var finalUrl = analyzeUrl.requestUrl;
    try {
      finalUrl = response.realUri.toString();
    } catch (_) {
      // 保留请求 URL。
    }

    return LegadoResponse(
      url: finalUrl,
      statusCode: response.statusCode ?? 0,
      body: body,
      headers: headers,
      callTimeMs: callTimeMs,
      bytes: bytes,
      charset:
          analyzeUrl.charset ??
          LegadoCharsetDetector.charsetFromContentType(contentType),
    );
  }

  Future<LegadoResponse?> _readCache(String key) async {
    final now = DateTime.now();
    final entry = _memoryCache[key];
    if (entry != null) {
      if (entry.isValid(cacheDuration, now)) return entry.response;
      _memoryCache.remove(key);
    }
    final dir = cacheDirectory;
    if (dir == null) return null;
    final file = File(p.join(dir.path, 'legado_http', '$key.json'));
    try {
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      final savedAt = DateTime.fromMillisecondsSinceEpoch(
        (decoded['savedAt'] as num?)?.toInt() ?? 0,
      );
      final cacheEntry = _CacheEntry(
        savedAt: savedAt,
        response: LegadoResponse(
          url: decoded['url']?.toString() ?? '',
          statusCode: (decoded['statusCode'] as num?)?.toInt() ?? 0,
          body: decoded['body']?.toString() ?? '',
          headers: _decodeHeaders(decoded['headers']),
          callTimeMs: (decoded['callTimeMs'] as num?)?.toInt() ?? 0,
          charset: decoded['charset']?.toString(),
        ),
      );
      if (!cacheEntry.isValid(cacheDuration, now)) {
        await file.delete();
        return null;
      }
      _memoryCache[key] = cacheEntry;
      return cacheEntry.response;
    } catch (_) {
      return null;
    }
  }

  Future<LegadoResponse> _requestHttp(
    AnalyzeUrl analyzeUrl, {
    required bool useCache,
    required bool reacquire,
  }) async {
    final headers = Map<String, String>.from(analyzeUrl.headerMap);
    final cookieKey = analyzeUrl.cookieKey;
    if (analyzeUrl.enabledCookieJar && cookieStore != null) {
      final merged = cookieStore!.merge(
        cookieKey,
        _getHeader(headers, 'cookie'),
      );
      if (merged.isNotEmpty) {
        _setHeader(headers, 'Cookie', merged);
      }
    }

    final method = analyzeUrl.httpMethod;
    final methodName =
        analyzeUrl.customMethod?.toUpperCase() ?? _methodName(method);
    final url = analyzeUrl.requestUrl;
    final bodyBytes = _buildBodyBytes(
      analyzeUrl,
      method,
      headers,
      methodName: methodName,
    );

    final cacheable = _isCacheable(analyzeUrl, method, headers);
    final cacheKey = cacheable
        ? _buildCacheKey(analyzeUrl, method, url, headers, bodyBytes)
        : null;

    if (useCache && !reacquire && cacheKey != null) {
      final cached = await _readCache(cacheKey);
      if (cached != null) return cached;
    }

    final attempts = 1 + (analyzeUrl.retry > 0 ? analyzeUrl.retry : 0);
    Object? lastError;
    for (var attempt = 0; attempt < attempts; attempt++) {
      await _acquireRateLimit(analyzeUrl);
      final stopwatch = Stopwatch()..start();
      try {
        final response = await _dio.request<Object?>(
          url,
          data: bodyBytes == null ? null : Uint8List.fromList(bodyBytes),
          options: Options(
            method: methodName,
            headers: headers,
            responseType: ResponseType.bytes,
            validateStatus: (_) => true,
            followRedirects: analyzeUrl.followRedirects ?? true,
            sendTimeout: analyzeUrl.timeout,
            receiveTimeout: analyzeUrl.timeout,
          ),
        );
        stopwatch.stop();
        final statusCode = response.statusCode ?? 0;
        final isLastAttempt = attempt == attempts - 1;
        final success =
            (statusCode >= 200 && statusCode < 300) ||
            (statusCode >= 300 && statusCode < 400);
        if (!success && !isLastAttempt) {
          continue;
        }

        final result = await _buildResponse(
          analyzeUrl,
          response,
          stopwatch.elapsedMilliseconds,
        );
        _saveResponseCookies(analyzeUrl, result);
        if (useCache && cacheKey != null) {
          await _writeCache(cacheKey, result);
        }
        return result;
      } on DioException catch (error) {
        lastError = error;
        if (attempt == attempts - 1) {
          throw LegadoHttpException(
            '请求失败($url): ${error.message ?? error.type.name}',
            cause: error,
          );
        }
      } on LegadoHttpException {
        rethrow;
      } catch (error) {
        lastError = error;
        if (attempt == attempts - 1) {
          throw LegadoHttpException('请求失败($url): $error', cause: error);
        }
      }
    }
    throw LegadoHttpException('请求失败($url): $lastError', cause: lastError);
  }

  Future<LegadoResponse> _requestWebView(
    AnalyzeUrl analyzeUrl,
    LegadoWebViewRunner runner, {
    required bool useCache,
    required bool reacquire,
  }) async {
    final headers = Map<String, String>.from(analyzeUrl.headerMap);
    if (analyzeUrl.enabledCookieJar && cookieStore != null) {
      final merged = cookieStore!.merge(
        analyzeUrl.cookieKey,
        _getHeader(headers, 'cookie'),
      );
      if (merged.isNotEmpty) {
        _setHeader(headers, 'Cookie', merged);
      }
    }
    var html = '';
    var url = analyzeUrl.requestUrl;
    if (analyzeUrl.httpMethod == LegadoRequestMethod.post) {
      // 与 Legado 保持一致：POST 先由 HTTP 客户端发送，再把响应 HTML 交给 WebView。
      final postResponse = await _requestHttp(
        analyzeUrl,
        useCache: useCache,
        reacquire: true,
      );
      html = postResponse.body;
      url = postResponse.url;
    } else {
      await _acquireRateLimit(analyzeUrl);
    }
    final result = await runner.load(
      LegadoWebViewRequest(
        url: url,
        html: html,
        headers: headers,
        javaScript: analyzeUrl.webJs,
        sourceRegex: analyzeUrl.sourceRegex,
        tag: analyzeUrl.sourceKey,
        delayMs: analyzeUrl.webViewDelayTime,
        timeoutMs: analyzeUrl.timeout?.inMilliseconds,
      ),
    );
    final response = LegadoResponse(
      url: result.url.isEmpty ? url : result.url,
      statusCode: result.statusCode,
      body: result.body,
      headers: result.headers,
      callTimeMs: result.callTimeMs,
      bytes: utf8.encode(result.body),
      charset: analyzeUrl.charset,
    );
    _saveResponseCookies(analyzeUrl, response);
    return response;
  }

  void _saveResponseCookies(AnalyzeUrl analyzeUrl, LegadoResponse response) {
    if (!analyzeUrl.enabledCookieJar || cookieStore == null) return;
    final setCookies = <String>[];
    response.headers.forEach((key, values) {
      if (key.toLowerCase() == 'set-cookie') {
        setCookies.addAll(values);
      }
    });
    if (setCookies.isNotEmpty) {
      cookieStore!.saveFromHeaders(analyzeUrl.cookieKey, setCookies);
    }
  }

  Future<void> _writeCache(String key, LegadoResponse response) async {
    final entry = _CacheEntry(savedAt: DateTime.now(), response: response);
    _memoryCache[key] = entry;
    final dir = cacheDirectory;
    if (dir == null) return;
    try {
      final file = File(p.join(dir.path, 'legado_http', '$key.json'));
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode({
          'savedAt': entry.savedAt.millisecondsSinceEpoch,
          'url': response.url,
          'statusCode': response.statusCode,
          'body': response.body,
          'headers': response.headers,
          'callTimeMs': response.callTimeMs,
          'charset': response.charset,
        }),
      );
    } catch (_) {
      // 缓存写入失败不影响请求结果。
    }
  }

  static String _buildCacheKey(
    AnalyzeUrl analyzeUrl,
    LegadoRequestMethod method,
    String url,
    Map<String, String> headers,
    List<int>? bodyBytes,
  ) {
    final headerEntries =
        headers.entries.map((e) => '${e.key.toLowerCase()}=${e.value}').toList()
          ..sort();
    final buffer = StringBuffer()
      ..writeln(_methodName(method))
      ..writeln(url)
      ..writeln(analyzeUrl.cookieKey)
      ..writeln(headerEntries.join('\n'))
      ..writeln(bodyBytes == null ? '' : base64Encode(bodyBytes))
      ..writeln(analyzeUrl.charset ?? '');
    return md5.convert(utf8.encode(buffer.toString())).toString();
  }

  static Map<String, List<String>> _decodeHeaders(Object? value) {
    final result = <String, List<String>>{};
    if (value is Map) {
      value.forEach((key, item) {
        if (item is List) {
          result[key.toString()] = item.map((e) => e.toString()).toList();
        } else if (item != null) {
          result[key.toString()] = [item.toString()];
        }
      });
    }
    return result;
  }

  static String? _findResponseHeader(
    Map<String, List<String>> headers,
    String name,
  ) {
    final lower = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == lower && entry.value.isNotEmpty) {
        return entry.value.first;
      }
    }
    return null;
  }

  static String? _getHeader(Map<String, String> headers, String name) {
    final lower = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == lower) return entry.value;
    }
    return null;
  }

  static String _hexEncode(List<int> bytes) {
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  static bool _isCacheable(
    AnalyzeUrl analyzeUrl,
    LegadoRequestMethod method,
    Map<String, String> headers,
  ) {
    if (analyzeUrl.customMethod != null) return false;
    if (method != LegadoRequestMethod.get) return false;
    if (_getHeader(headers, 'cookie') != null) return false;
    if (_getHeader(headers, 'authorization') != null) return false;
    if (analyzeUrl.type != null && analyzeUrl.type!.trim().isNotEmpty) {
      return false;
    }
    return true;
  }

  static String _methodName(LegadoRequestMethod method) {
    switch (method) {
      case LegadoRequestMethod.post:
        return 'POST';
      case LegadoRequestMethod.head:
        return 'HEAD';
      case LegadoRequestMethod.get:
        return 'GET';
    }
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
      headers.remove(key);
    }
    headers[name] = value;
  }
}

/// 请求异常（网络失败或重试耗尽）。
class LegadoHttpException implements Exception {
  final String message;
  final Object? cause;

  LegadoHttpException(this.message, {this.cause});

  @override
  String toString() => 'LegadoHttpException: $message';
}

/// Legado 请求的响应结果。
class LegadoResponse {
  /// 最终地址（跟随重定向之后）。
  final String url;

  final int statusCode;
  final String body;
  final Map<String, List<String>> headers;
  final int callTimeMs;
  final List<int>? bytes;
  final String? charset;
  LegadoResponse({
    required this.url,
    required this.statusCode,
    required this.body,
    required this.headers,
    required this.callTimeMs,
    this.bytes,
    this.charset,
  });

  bool get isSuccessful => statusCode >= 200 && statusCode < 300;

  String? header(String name) {
    final lower = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == lower && entry.value.isNotEmpty) {
        return entry.value.first;
      }
    }
    return null;
  }
}

/// 书源要求 `webView: true` 抓取，但当前未提供 WebView 实现。
class LegadoWebViewUnsupportedException implements Exception {
  final String url;

  LegadoWebViewUnsupportedException(this.url);

  @override
  String toString() => '当前平台暂不支持 WebView 抓取: $url';
}

class _CacheEntry {
  final DateTime savedAt;
  final LegadoResponse response;

  _CacheEntry({required this.savedAt, required this.response});

  bool isValid(Duration? duration, DateTime now) {
    if (duration == null) return true;
    return now.difference(savedAt) < duration;
  }
}
