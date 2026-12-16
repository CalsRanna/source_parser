import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/legado/net/charset_detector.dart';

/// 一次回放请求的快照（供测试断言方法、URL、Header 与请求体）。
class ReplayRequest {
  final String method;
  final String url;
  final Map<String, String> headers;
  final String body;
  final Uri uri;

  ReplayRequest({
    required this.method,
    required this.url,
    required this.headers,
    required this.body,
    required this.uri,
  });

  String get path => uri.path;

  String get host => uri.host;

  Map<String, String> get query {
    return uri.queryParameters;
  }

  @override
  String toString() => '$method $url';
}

/// 单条回放路由。
class ReplayRoute {
  final String? method;
  final String? host;
  final String? path;
  final String? pathPrefix;
  final RegExp? pathRegex;
  final Map<String, String>? query;
  final String? urlContains;
  final String? bodyContains;
  final bool any;
  final int status;
  final Map<String, List<String>> headers;
  final List<int> bytes;

  ReplayRoute({
    this.method,
    this.host,
    this.path,
    this.pathPrefix,
    this.pathRegex,
    this.query,
    this.urlContains,
    this.bodyContains,
    this.any = false,
    this.status = 200,
    this.headers = const {},
    this.bytes = const [],
  });

  factory ReplayRoute.fromJson(Map<String, dynamic> json) {
    final body = json['body']?.toString() ?? '';
    final encoding = json['encoding']?.toString();
    final bytes = encoding != null && encoding.trim().isNotEmpty
        ? LegadoCharsetDetector.encode(body, encoding)
        : utf8.encode(body);
    final rawHeaders = <String, dynamic>{};
    final headers = json['headers'];
    if (headers is Map) {
      headers.forEach((key, value) {
        rawHeaders[key.toString()] = value;
      });
    }
    final normalizedHeaders = <String, List<String>>{};
    final hasContentType = rawHeaders.keys.any(
      (key) => key.toLowerCase() == 'content-type',
    );
    if (!hasContentType) {
      normalizedHeaders['content-type'] = [
        json['contentType']?.toString() ?? 'text/html; charset=utf-8',
      ];
    }
    rawHeaders.forEach((key, value) {
      if (value is List) {
        normalizedHeaders[key] = value.map((item) => item.toString()).toList();
      } else if (value != null) {
        normalizedHeaders[key] = [value.toString()];
      }
    });
    final rawQuery = json['query'];
    Map<String, String>? query;
    if (rawQuery is Map) {
      query = rawQuery.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      );
    }
    return ReplayRoute(
      method: json['method']?.toString().toUpperCase(),
      host: json['host']?.toString(),
      path: json['path']?.toString(),
      pathPrefix: json['pathPrefix']?.toString(),
      pathRegex: json['pathRegex'] == null
          ? null
          : RegExp(json['pathRegex'].toString()),
      query: query,
      urlContains: json['urlContains']?.toString(),
      bodyContains: json['bodyContains']?.toString(),
      any: json['any'] == true,
      status: (json['status'] as num?)?.toInt() ?? 200,
      headers: normalizedHeaders,
      bytes: bytes,
    );
  }

  bool matches(ReplayRequest request) {
    if (any) return true;
    if (method != null && method != request.method) return false;
    if (host != null && host != request.host) return false;
    if (path != null && path != request.path) return false;
    if (pathPrefix != null && !request.path.startsWith(pathPrefix!)) {
      return false;
    }
    if (pathRegex != null && !pathRegex!.hasMatch(request.path)) {
      return false;
    }
    if (urlContains != null && !request.url.contains(urlContains!)) {
      return false;
    }
    if (bodyContains != null && !request.body.contains(bodyContains!)) {
      return false;
    }
    if (query != null) {
      for (final entry in query!.entries) {
        final actual = request.query[entry.key];
        if (actual == null || actual != entry.value) {
          return false;
        }
      }
    }
    return true;
  }
}

/// 从 JSON 文件加载的离线书源 + 响应夹具。
class ReplayBundle {
  final String name;
  final int sourceIndex;
  final Map<String, dynamic> sourceJson;
  final Map<String, dynamic> expect;
  final List<ReplayRoute> routes;

  const ReplayBundle({
    required this.name,
    required this.sourceIndex,
    required this.sourceJson,
    required this.expect,
    required this.routes,
  });

  factory ReplayBundle.fromFile(String path) {
    final decoded = jsonDecode(File(path).readAsStringSync());
    final map = Map<String, dynamic>.from(decoded as Map);
    final rawSource = Map<String, dynamic>.from(map['source'] as Map);
    final routes = <ReplayRoute>[];
    final rawRoutes = map['responses'] as List? ?? const [];
    for (final item in rawRoutes) {
      routes.add(ReplayRoute.fromJson(Map<String, dynamic>.from(item as Map)));
    }
    final rawExpect = map['expect'];
    return ReplayBundle(
      name: map['name']?.toString() ?? path,
      sourceIndex: (map['corpusIndex'] as num?)?.toInt() ?? -1,
      sourceJson: rawSource,
      expect: rawExpect is Map
          ? Map<String, dynamic>.from(rawExpect)
          : const <String, dynamic>{},
      routes: routes,
    );
  }

  LegadoBookSource toBookSource() => LegadoBookSource.fromJson(sourceJson);
}

/// Dio 离线回放适配器：按夹具路由返回响应，绝不访问真实网络。
class ReplayHttpAdapter implements HttpClientAdapter {
  final List<ReplayRoute> routes;
  final List<ReplayRequest> requests = [];
  final List<ReplayRequest> unmatched = [];

  ReplayHttpAdapter(this.routes);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final bytes = <int>[];
    if (requestStream != null) {
      await for (final chunk in requestStream) {
        bytes.addAll(chunk);
      }
    }
    final headers = <String, String>{};
    options.headers.forEach((key, value) {
      if (value != null) headers[key.toLowerCase()] = value.toString();
    });
    final uri = Uri.parse(options.uri.toString());
    final request = ReplayRequest(
      method: options.method.toUpperCase(),
      url: options.uri.toString(),
      headers: headers,
      body: utf8.decode(bytes, allowMalformed: true),
      uri: uri,
    );
    requests.add(request);
    for (final route in routes) {
      if (!route.matches(request)) continue;
      return ResponseBody.fromBytes(
        route.bytes,
        route.status,
        headers: route.headers,
      );
    }
    unmatched.add(request);
    return ResponseBody.fromBytes(
      utf8.encode('未匹配回放夹具: ${request.method} ${request.url}'),
      404,
      headers: const {
        'content-type': ['text/plain; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
