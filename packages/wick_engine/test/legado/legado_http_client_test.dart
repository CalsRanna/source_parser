import 'dart:convert';
import 'dart:io';

import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';
import 'package:wick_engine/legado/model/book_source.dart';
import 'package:wick_engine/legado/net/analyze_url.dart';
import 'package:wick_engine/legado/net/cookie_store.dart';
import 'package:wick_engine/legado/net/legado_http_client.dart';

void main() {
  late _TestServer server;

  setUpAll(() async {
    server = _TestServer();
    await server.start();
  });

  tearDownAll(() async {
    await server.stop();
  });

  setUp(() {
    server.requests.clear();
    server.cacheHits = 0;
    server.retryCount = 0;
  });

  group('LegadoHttpClient 请求能力', () {
    test('GET 请求下发合并后的 headers 与默认 UA', () async {
      final client = LegadoHttpClient();
      final rule =
          '${server.base}/echo,${jsonEncode({
            'headers': {'X-Custom': 'yes'},
          })}';
      final url = AnalyzeUrl(
        rule,
        header: jsonEncode({
          'User-Agent': 'SrcUA',
          'Referer': 'https://ref.example',
        }),
      );
      final response = await client.request(url);
      expect(response.statusCode, 200);
      final echo = jsonDecode(response.body) as Map<String, dynamic>;
      expect(echo['method'], 'GET');
      expect(echo['uri'], '/echo');
      final requestHeaders = echo['headers'] as Map<String, dynamic>;
      expect(requestHeaders['user-agent'], 'SrcUA');
      expect(requestHeaders['referer'], 'https://ref.example');
      expect(requestHeaders['x-custom'], 'yes');
      expect(requestHeaders.containsKey('cookie'), isFalse);

      final defaultUaResponse = await client.request(
        AnalyzeUrl('${server.base}/echo'),
      );
      final defaultEcho =
          jsonDecode(defaultUaResponse.body) as Map<String, dynamic>;
      expect(
        (defaultEcho['headers'] as Map<String, dynamic>)['user-agent'],
        contains('Mozilla/5.0'),
      );
    });

    test('GET 查询参数按 UTF-8 编码后发送', () async {
      final client = LegadoHttpClient();
      final url = AnalyzeUrl('${server.base}/echo?q={{key}}', key: '遮天');
      final response = await client.request(url);
      final echo = jsonDecode(response.body) as Map<String, dynamic>;
      expect(echo['uri'], '/echo?q=%E9%81%AE%E5%A4%A9');
      expect(server.requests.single.uri, '/echo?q=%E9%81%AE%E5%A4%A9');
    });

    test('POST 表单按 GBK 编码并设置表单 Content-Type', () async {
      final client = LegadoHttpClient();
      final option = jsonEncode({
        'method': 'POST',
        'body': 'q=中文&p={{page}}',
        'charset': 'gbk',
      });
      final response = await client.request(
        AnalyzeUrl('${server.base}/post,$option', page: 2),
      );
      expect(response.body, 'q=%D6%D0%CE%C4&p=2');
      final recorded = server.requests.single;
      expect(recorded.method, 'POST');
      expect(
        recorded.headers['content-type'],
        startsWith('application/x-www-form-urlencoded'),
      );
    });

    test('POST JSON 对象 body 自动编码并设置 application/json', () async {
      final client = LegadoHttpClient();
      final option = jsonEncode({
        'method': 'POST',
        'body': {'title': '中文', 'page': '{{page}}'},
      });
      final response = await client.request(
        AnalyzeUrl('${server.base}/post,$option', page: 1),
      );
      expect(response.body, '{"title":"中文","page":"1"}');
      final recorded = server.requests.single;
      expect(recorded.headers['content-type'], startsWith('application/json'));
    });

    test('POST 显式 Content-Type 含 gbk 时按该编码发送原始 body', () async {
      final client = LegadoHttpClient();
      const rawBody = '{"t":"中文"}';
      final option = jsonEncode({
        'method': 'POST',
        'body': rawBody,
        'headers': {'Content-Type': 'application/json; charset=gbk'},
      });
      final response = await client.request(
        AnalyzeUrl('${server.base}/post,$option'),
      );
      expect(response.body, rawBody);
      final recorded = server.requests.single;
      expect(recorded.headers['content-type'], 'application/json; charset=gbk');
      expect(recorded.body, gbk.encode(rawBody));
    });

    test('响应编码探测：meta 声明与响应头声明', () async {
      final client = LegadoHttpClient();
      final metaResponse = await client.request(
        AnalyzeUrl('${server.base}/gbk-meta'),
      );
      expect(metaResponse.body, contains('中文内容'));
      final headerResponse = await client.request(
        AnalyzeUrl('${server.base}/gbk-header'),
      );
      expect(headerResponse.body, '中文内容');
    });

    test('URL 选项 charset 覆盖页面 meta 声明', () async {
      final client = LegadoHttpClient();
      final option = jsonEncode({'charset': 'gbk'});
      final response = await client.request(
        AnalyzeUrl('${server.base}/misleading,$option'),
      );
      expect(response.body, '<meta charset="utf-8">中文');
    });

    test('CookieJar 自动保存、回传、合并与清除', () async {
      final store = LegadoCookieStore();
      final client = LegadoHttpClient(cookieStore: store);
      AnalyzeUrl build(String path, {Map<String, String>? headers}) {
        final headerJson = headers == null
            ? ''
            : ',${jsonEncode({'headers': headers})}';
        return AnalyzeUrl(
          '${server.base}$path$headerJson',
          sourceKey: server.base,
          enabledCookieJar: true,
        );
      }

      await client.request(build('/cookie-set'));
      expect(store.getCookie('127.0.0.1'), contains('sid=abc'));
      expect(store.getCookie('127.0.0.1'), contains('theme=dark'));

      final check = await client.request(build('/cookie-check'));
      var echo = jsonDecode(check.body) as Map<String, dynamic>;
      expect(echo['cookie'], contains('sid=abc'));
      expect(echo['cookie'], contains('theme=dark'));

      final override = await client.request(
        build('/cookie-check', headers: {'Cookie': 'sid=override'}),
      );
      echo = jsonDecode(override.body) as Map<String, dynamic>;
      expect(echo['cookie'], contains('sid=override'));
      expect(echo['cookie'], isNot(contains('sid=abc')));

      await client.request(build('/cookie-clear'));
      final afterClear = await client.request(build('/cookie-check'));
      echo = jsonDecode(afterClear.body) as Map<String, dynamic>;
      expect(echo['cookie'], isNot(contains('sid=')));
      expect(echo['cookie'], contains('theme=dark'));
    });

    test('enabledCookieJar 为 false 时不保存也不发送 Cookie', () async {
      final store = LegadoCookieStore();
      final client = LegadoHttpClient(cookieStore: store);
      await client.request(
        AnalyzeUrl(
          '${server.base}/cookie-set',
          sourceKey: server.base,
          enabledCookieJar: false,
        ),
      );
      expect(store.getCookie('127.0.0.1'), isEmpty);

      store.setCookie('127.0.0.1', 'sid', 'should-not-send');
      final check = await client.request(
        AnalyzeUrl(
          '${server.base}/cookie-check',
          sourceKey: server.base,
          enabledCookieJar: false,
        ),
      );
      final echo = jsonDecode(check.body) as Map<String, dynamic>;
      expect(echo['cookie'], isNot(contains('should-not-send')));
    });

    test('跟随重定向并记录最终 URL，可关闭重定向跟随', () async {
      final client = LegadoHttpClient();
      final followed = await client.request(
        AnalyzeUrl('${server.base}/redirect'),
      );
      expect(followed.statusCode, 200);
      expect(followed.body, 'hello');
      expect(followed.url, endsWith('/text'));

      final option = jsonEncode({'followRedirects': false});
      final notFollowed = await client.request(
        AnalyzeUrl('${server.base}/redirect,$option'),
      );
      expect(notFollowed.statusCode, 302);
      expect(notFollowed.url, endsWith('/redirect'));
    });

    test('按 retry 选项重试非 2xx 响应', () async {
      final client = LegadoHttpClient();
      server.retryCount = 0;
      final option = jsonEncode({'retry': 2});
      final response = await client.request(
        AnalyzeUrl('${server.base}/retry,$option'),
      );
      expect(response.statusCode, 200);
      expect(response.body, 'ok');
      expect(server.retryCount, 3);

      server.retryCount = 0;
      final noRetry = await client.request(AnalyzeUrl('${server.base}/retry'));
      expect(noRetry.statusCode, 500);
      expect(noRetry.body, 'fail');
      expect(server.retryCount, 1);
    });

    test('bodyJs 对响应体二次处理', () async {
      final client = LegadoHttpClient();
      final option = jsonEncode({'bodyJs': "result + '!'"});
      final response = await client.request(
        AnalyzeUrl('${server.base}/body-js,$option'),
      );
      expect(response.body, 'abc!');
    });

    test('type 选项输出字节的十六进制字符串', () async {
      final client = LegadoHttpClient();
      final option = jsonEncode({'type': 'hex'});
      final response = await client.request(
        AnalyzeUrl('${server.base}/hex,$option'),
      );
      expect(response.body, '6869');
    });

    test('超时选项生效并抛出 LegadoHttpException', () async {
      final client = LegadoHttpClient();
      final option = jsonEncode({'timeout': 100});
      await expectLater(
        client.request(AnalyzeUrl('${server.base}/slow,$option')),
        throwsA(isA<LegadoHttpException>()),
      );
    });

    test('webView 请求在未注入抓取器时抛出未支持异常', () async {
      final client = LegadoHttpClient();
      final option = jsonEncode({'webView': true});
      await expectLater(
        client.request(AnalyzeUrl('${server.base}/echo,$option')),
        throwsA(isA<LegadoWebViewUnsupportedException>()),
      );
    });
  });

  group('LegadoHttpClient 缓存', () {
    test('GET 命中缓存，reacquire 刷新，不同 header 隔离，文件缓存可跨实例复用', () async {
      final cacheDir = await Directory.systemTemp.createTemp(
        'legado_http_cache_test_',
      );
      try {
        final client = LegadoHttpClient(cacheDirectory: cacheDir);
        final rule = '${server.base}/cache';

        final first = await client.request(AnalyzeUrl(rule), useCache: true);
        expect(first.body, '1');
        expect(server.cacheHits, 1);

        final second = await client.request(AnalyzeUrl(rule), useCache: true);
        expect(second.body, '1');
        expect(server.cacheHits, 1);

        final refreshed = await client.request(
          AnalyzeUrl(rule),
          useCache: true,
          reacquire: true,
        );
        expect(refreshed.body, '2');
        expect(server.cacheHits, 2);

        final variant = await client.request(
          AnalyzeUrl(
            '$rule,${jsonEncode({
              'headers': {'X-Variant': 'a'},
            })}',
          ),
          useCache: true,
        );
        expect(variant.body, '3');
        expect(server.cacheHits, 3);

        final anotherClient = LegadoHttpClient(cacheDirectory: cacheDir);
        final fromFile = await anotherClient.request(
          AnalyzeUrl(rule),
          useCache: true,
        );
        expect(fromFile.body, '2');
        expect(server.cacheHits, 3);

        await client.clearCache();
        final afterClear = await client.request(
          AnalyzeUrl(rule),
          useCache: true,
        );
        expect(afterClear.body, '4');
        expect(server.cacheHits, 4);
      } finally {
        await cacheDir.delete(recursive: true);
      }
    });

    test('POST 请求与带 Cookie 的请求不缓存', () async {
      final store = LegadoCookieStore();
      final client = LegadoHttpClient(cookieStore: store);
      final rule = '${server.base}/cache';

      final postRule = '$rule,${jsonEncode({'method': 'POST', 'body': 'a=1'})}';
      final p1 = await client.request(AnalyzeUrl(postRule), useCache: true);
      final p2 = await client.request(AnalyzeUrl(postRule), useCache: true);
      expect([p1.body, p2.body], ['1', '2']);
      expect(server.cacheHits, 2);

      store.setCookie('127.0.0.1', 'sid', 'abc');
      final c1 = await client.request(AnalyzeUrl(rule), useCache: true);
      final c2 = await client.request(AnalyzeUrl(rule), useCache: true);
      expect([c1.body, c2.body], ['3', '4']);
      expect(server.cacheHits, 4);
    });
  });

  group('LegadoSourceEngine 请求接入', () {
    test('buildRequest 使用书源 header、Cookie 开关与 URL 规则', () {
      final source = LegadoBookSource(
        bookSourceUrl: 'https://source.example',
        bookSourceName: '测试源',
        header: jsonEncode({'X-Source': 'eng'}),
      );
      final analyzeUrl = LegadoSourceEngine.instance.buildRequest(
        source,
        '/search?q={{key}}&page={{page}}',
        baseUrl: 'https://example.com',
        key: '遮天',
        page: 2,
      );
      expect(
        analyzeUrl.requestUrl,
        'https://example.com/search?q=%E9%81%AE%E5%A4%A9&page=2',
      );
      expect(analyzeUrl.headerMap['X-Source'], 'eng');
      expect(analyzeUrl.cookieKey, 'source.example');
    });

    test('fetch 发送真实请求并返回解码后的响应', () async {
      final source = LegadoBookSource(
        bookSourceUrl: server.base,
        bookSourceName: '本地测试源',
        header: jsonEncode({'X-Source': 'eng', 'User-Agent': 'EngineUA'}),
      );
      final response = await LegadoSourceEngine.instance.fetch(
        source,
        '${server.base}/echo',
      );
      expect(response.statusCode, 200);
      final echo = jsonDecode(response.body) as Map<String, dynamic>;
      expect(echo['method'], 'GET');
      final requestHeaders = echo['headers'] as Map<String, dynamic>;
      expect(requestHeaders['x-source'], 'eng');
      expect(requestHeaders['user-agent'], 'EngineUA');
    });
  });
}

class _RecordedRequest {
  final String method;
  final String uri;
  final Map<String, String> headers;
  final List<int> body;

  _RecordedRequest(this.method, this.uri, this.headers, this.body);
}

class _TestServer {
  late HttpServer server;
  final List<_RecordedRequest> requests = [];
  int cacheHits = 0;
  int retryCount = 0;

  String get base => 'http://127.0.0.1:${server.port}';

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(_handle);
  }

  Future<void> stop() => server.close(force: true);

  Future<void> _handle(HttpRequest request) async {
    try {
      final chunks = <int>[];
      await for (final chunk in request) {
        chunks.addAll(chunk);
      }
      final headers = <String, String>{};
      request.headers.forEach((name, values) {
        headers[name.toLowerCase()] = values.join(', ');
      });
      final uri = request.uri;
      requests.add(
        _RecordedRequest(request.method, uri.toString(), headers, chunks),
      );
      final response = request.response;
      switch (uri.path) {
        case '/echo':
          response.headers.contentType = ContentType.json;
          response.write(
            jsonEncode({
              'method': request.method,
              'uri': uri.toString(),
              'headers': headers,
              'bodyBase64': base64Encode(chunks),
            }),
          );
        case '/text':
          response.write('hello');
        case '/gbk-meta':
          response.headers.set('content-type', 'text/html');
          response.add(
            gbk.encode(
              '<html><head><meta charset="gbk"></head><body>中文内容</body></html>',
            ),
          );
        case '/gbk-header':
          response.headers.set('content-type', 'text/html; charset=gbk');
          response.add(gbk.encode('中文内容'));
        case '/misleading':
          response.headers.set('content-type', 'text/html');
          response.add(gbk.encode('<meta charset="utf-8">中文'));
        case '/cookie-set':
          response.headers.add('Set-Cookie', 'sid=abc; Path=/');
          response.headers.add('Set-Cookie', 'theme=dark; Max-Age=3600');
          response.write('ok');
        case '/cookie-clear':
          response.headers.add('Set-Cookie', 'sid=; Max-Age=0');
          response.write('cleared');
        case '/cookie-check':
          response.headers.contentType = ContentType.json;
          response.write(jsonEncode({'cookie': headers['cookie'] ?? ''}));
        case '/redirect':
          response.statusCode = 302;
          response.headers.set('location', '/text');
        case '/retry':
          retryCount++;
          if (retryCount < 3) {
            response.statusCode = 500;
            response.write('fail');
          } else {
            response.write('ok');
          }
        case '/post':
          response.headers.set(
            'content-type',
            headers['content-type'] ?? 'application/octet-stream',
          );
          response.add(chunks);
        case '/body-js':
          response.write('abc');
        case '/hex':
          response.add([0x68, 0x69]);
        case '/cache':
          cacheHits++;
          response.write('$cacheHits');
        case '/slow':
          await Future<void>.delayed(const Duration(milliseconds: 400));
          response.write('slow');
        default:
          response.statusCode = 404;
          response.write('not found');
      }
    } catch (_) {
      // 连接可能已被超时测试关闭，忽略写入错误。
    }
    try {
      await request.response.close();
    } catch (_) {}
  }
}
