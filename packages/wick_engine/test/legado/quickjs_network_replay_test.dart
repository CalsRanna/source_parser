import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wick_engine/legado/js/legado_js_host.dart';
import 'package:wick_engine/legado/js/legado_js_runner.dart';
import 'package:wick_engine/legado/js/quickjs_js_runtime.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';
import 'package:wick_engine/legado/model/book_source.dart';
import 'package:wick_engine/legado/net/cookie_store.dart';
import 'package:wick_engine/legado/net/legado_http_client.dart';
import 'package:wick_engine/legado/rule/js_runtime.dart';

import 'quickjs_test_helper.dart';

void main() {
  setUpAll(ensureQuickJsLibrary);

  late HttpServer server;
  late String baseUrl;
  var requestCount = 0;
  var counter = 0;

  setUp(() async {
    requestCount = 0;
    counter = 0;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://${server.address.address}:${server.port}';
    server.listen((request) async {
      requestCount++;
      final path = request.uri.path;
      final response = request.response;
      if (request.method == 'HEAD') {
        if (path == '/head') {
          response.headers.set('x-head', 'yes');
        }
        await response.close();
        return;
      }
      try {
        switch (path) {
          case '/api':
            response.headers.contentType = ContentType.json;
            response.write(
              jsonEncode({
                'name': '元夕',
                'items': ['a', 'b'],
              }),
            );
            break;
          case '/a':
            response.write('A');
            break;
          case '/b':
            response.write('B');
            break;
          case '/num':
            response.write(request.uri.queryParameters['i'] ?? '');
            break;
          case '/counter':
            counter++;
            response.write('$counter');
            break;
          case '/set-cookie':
            response.headers.add(
              HttpHeaders.setCookieHeader,
              'sid=xyz; Path=/',
            );
            response.write('set');
            break;
          case '/cookie-check':
            response.write(request.headers.value('cookie') ?? '');
            break;
          case '/echo':
            final body = await utf8.decoder.bind(request).join();
            response.headers.contentType = ContentType.json;
            response.write(
              jsonEncode({
                'method': request.method,
                'path': request.uri.path,
                'body': body,
                'cookie': request.headers.value('cookie'),
                'xTest': request.headers.value('x-test'),
                'authorization': request.headers.value('authorization') ?? '',
                'contentType': request.headers.value('content-type'),
              }),
            );
            break;
          case '/head':
          case '/get':
            response.headers.set('x-head', 'yes');
            response.write('get-body');
            break;
          case '/bytes':
            response.headers.contentType = ContentType.binary;
            response.add([0, 1, 2, 255]);
            break;
          case '/static/import.txt':
            response.write('导入脚本内容');
            break;
          default:
            response.statusCode = 404;
            response.write('not-found');
        }
      } catch (error) {
        response.statusCode = 500;
        response.write(error.toString());
      }
      await response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  LegadoQuickJsRuntime createRuntime({
    LegadoCookieStore? cookieStore,
    LegadoHttpClient? httpClient,
    LegadoJsHost? host,
    Directory? fileDirectory,
  }) {
    final store = cookieStore ?? LegadoCookieStore();
    final client = httpClient ?? LegadoHttpClient(cookieStore: store);
    final jsHost =
        host ?? LegadoJsHost(cookieStore: store, fileDirectory: fileDirectory);
    return LegadoQuickJsRuntime(
      host: jsHost,
      resolver: LegadoJsNetworkResolver(httpClient: client).resolve,
    );
  }

  Future<Object?> runJs(
    String script, {
    Map<String, Object?> bindings = const {},
    Directory? fileDirectory,
  }) async {
    final runtime = createRuntime(fileDirectory: fileDirectory);
    try {
      return await runtime.evaluateAsync(script, bindings);
    } finally {
      runtime.dispose();
    }
  }

  group('java.ajax 中断-重放', () {
    test('ajax 返回响应文本', () async {
      final result = await runJs(
        'java.ajax(base + "/api")',
        bindings: {'base': baseUrl},
      );
      final data = jsonDecode(result as String) as Map;
      expect(data['name'], '元夕');
      expect(requestCount, 1);
    });

    test('连续多个 ajax 调用依次重放', () async {
      final result = await runJs(
        'var a = java.ajax(base + "/a"); '
        'var b = java.ajax(base + "/b"); '
        'a + b',
        bindings: {'base': baseUrl},
      );
      expect(result, 'AB');
      expect(requestCount, 2);
    });

    test('循环中动态 URL 的 ajax 重放', () async {
      final result = await runJs(
        'var s = ""; '
        'for (var i = 0; i < 3; i++) { '
        '  s += java.ajax(base + "/num?i=" + i); '
        '} '
        's',
        bindings: {'base': baseUrl},
      );
      expect(result, '012');
      expect(requestCount, 3);
    });

    test('相同请求在重放中使用响应记忆表', () async {
      final result = await runJs(
        'java.ajax(base + "/counter") + "," + java.ajax(base + "/counter")',
        bindings: {'base': baseUrl},
      );
      expect(result, '1,1');
      expect(requestCount, 1);
    });

    test('ajaxAll 并发拉取并返回响应对象列表', () async {
      final result = await runJs(
        'var list = java.ajaxAll([base + "/a", base + "/b"]); '
        'list.map(function (r) { '
        '  return r.body() + ":" + r.code() + ":" + r.isSuccessful(); '
        '}).join("|")',
        bindings: {'base': baseUrl},
      );
      expect(result, 'A:200:true|B:200:true');
      expect(requestCount, 2);
    });

    test('ajax 失败返回错误文本而不是抛出异常', () async {
      final result = await runJs('java.ajax("http://127.0.0.1:1/unreachable")');
      expect(result, isA<String>());
      expect((result as String).isNotEmpty, isTrue);
    });
  });

  group('java.connect / get / head / post', () {
    test('connect 返回 StrResponse 风格对象', () async {
      final result = await runJs(
        'var r = java.connect(base + "/echo", {"X-Test": "yes"}); '
        'var d = JSON.parse(r.body()); '
        '[r.code(), r.statusCode(), r.isSuccessful(), '
        'd.xTest, r.url()].join("|")',
        bindings: {'base': baseUrl},
      );
      expect(result, '200|200|true|yes|$baseUrl/echo');
    });

    test('java.get 携带自定义 headers', () async {
      final result = await runJs(
        'var r = java.get(base + "/echo", {"X-Test": "g"}); '
        'var d = JSON.parse(r.body()); '
        'r.statusCode() + "|" + d.xTest + "|" + d.method',
        bindings: {'base': baseUrl},
      );
      expect(result, '200|g|GET');
    });

    test('java.post 发送原始 body', () async {
      final result = await runJs(
        'var r = java.post(base + "/echo", JSON.stringify({a: 1}), '
        '{"Content-Type": "application/json"}); '
        'var d = JSON.parse(r.body()); '
        'd.method + "|" + d.body + "|" + d.contentType',
        bindings: {'base': baseUrl},
      );
      expect(result, 'POST|{"a":1}|application/json');
    });

    test('java.head 返回状态码与响应头', () async {
      final result = await runJs(
        'var r = java.head(base + "/head", {}); '
        'r.statusCode() + "|" + r.header("x-head")',
        bindings: {'base': baseUrl},
      );
      expect(result, '200|yes');
    });
  });

  group('JS 网络请求与 Cookie', () {
    test('响应 Set-Cookie 保存并在后续 ajax 中自动携带', () async {
      final result = await runJs(
        'java.ajax(base + "/set-cookie"); '
        'java.ajax(base + "/cookie-check")',
        bindings: {
          'base': baseUrl,
          'source': {'bookSourceUrl': baseUrl, 'enabledCookieJar': true},
        },
      );
      expect(result, 'sid=xyz');
    });

    test('js 代码通过 cookie 对象设置 Cookie 并随请求发送', () async {
      final result = await runJs(
        'cookie.setCookie(base + "/", "token=abc"); '
        'java.ajax(base + "/cookie-check")',
        bindings: {
          'base': baseUrl,
          'source': {'bookSourceUrl': baseUrl, 'enabledCookieJar': true},
        },
      );
      expect(result, contains('token=abc'));
    });

    test('getStrResponse 通过重放返回响应对象', () async {
      final result = await runJs(
        '(function () { '
        'var r = java.getStrResponse(base + "/api"); '
        'return r.code() + "|" + JSON.parse(r.body()).name; '
        '})()',
        bindings: {'base': baseUrl},
      );
      expect(result, '200|元夕');
    });

    test('java.getHeaderMap().put 修改的 Header 随 JS 请求发送', () async {
      final result = await runJs(
        '(function () { '
        'java.getHeaderMap().put("Authorization", "Bearer tok"); '
        'var r = java.getStrResponse(base + "/echo"); '
        'return JSON.parse(r.body()).authorization; '
        '})()',
        bindings: {
          'base': baseUrl,
          'source': {
            'bookSourceUrl': baseUrl,
            'bookSourceName': '测试源',
            'header': '{}',
            'enabledCookieJar': false,
          },
        },
      );
      expect(result, 'Bearer tok');
    });
  });

  group('LegadoSourceEngine 接入 QuickJS', () {
    late LegadoBookSource source;

    setUp(() {
      source = LegadoBookSource.fromJson({
        'bookSourceUrl': baseUrl,
        'bookSourceName': '测试源',
        'header': '',
        'enabledCookieJar': true,
      });
    });

    test('runWithJsReplay 重放整个规则操作', () async {
      final engine = LegadoSourceEngine.instance;
      final rule = engine.createAnalyzeRule(content: '', source: source);
      final result = await engine.runWithJsReplay(
        () => rule.getString(
          '@js: var data = JSON.parse('
          'java.ajax(source.bookSourceUrl + "/api")); '
          'data.name + ":" + data.items.length',
        ),
      );
      expect(result, '元夕:2');
    });

    test('evaluateJs 异步执行脚本并自动解析 ajax', () async {
      final engine = LegadoSourceEngine.instance;
      final result = await engine.evaluateJs(
        'java.ajax(source.bookSourceUrl + "/api")',
        bindings: {'source': source.toJson()},
      );
      final data = jsonDecode(result as String) as Map;
      expect(data['name'], '元夕');
    });

    test('buildRequest 中的 {{}} 与 @js 使用 QuickJS 访问 source', () {
      final engine = LegadoSourceEngine.instance;
      final byBrace = engine.buildRequest(
        source,
        '{{source.bookSourceUrl}}/api',
      );
      expect(byBrace.url, '$baseUrl/api');

      final byJs = engine.buildRequest(
        source,
        '@js: source.bookSourceUrl + "/js-list"',
      );
      expect(byJs.url, '$baseUrl/js-list');
    });

    test('fetch 通过默认运行时解析 URL 模板', () async {
      final engine = LegadoSourceEngine.instance;
      final response = await engine.fetch(
        source,
        '{{source.bookSourceUrl}}/api',
      );
      expect(response.statusCode, 200);
      expect(response.body, contains('元夕'));
    });

    LegadoBookSource withLoginCheck(String script) =>
        LegadoBookSource.fromJson({...source.toJson(), 'loginCheckJs': script});

    test('loginCheckJs 改写响应体', () async {
      final engine = LegadoSourceEngine.instance;
      final response = await engine.fetch(
        withLoginCheck('result.body().replace("元夕", "元夕改")'),
        '$baseUrl/api',
      );
      expect(response.body, contains('元夕改'));
      expect(response.body, isNot(contains('"元夕"')));
    });

    test('loginCheckJs 使用 StrResponse 替换响应并访问 headers/request', () async {
      final engine = LegadoSourceEngine.instance;
      final response = await engine.fetch(
        withLoginCheck(r'''
var body = result.body();
var cookie = result.headers().get('set-cookie');
var method = result.request().method();
result = Packages.io.legado.app.help.http.StrResponse(
  result.url(), body + '|' + cookie + '|' + method + '|' + result.code());
result;
'''),
        '$baseUrl/set-cookie',
      );
      expect(response.body, 'set|sid=xyz; Path=/|GET|200');
      expect(response.url, '$baseUrl/set-cookie');
    });

    test('loginCheckJs 抛错向上传播', () async {
      final engine = LegadoSourceEngine.instance;
      await expectLater(
        engine.fetch(
          withLoginCheck("throw new Error('login expired');"),
          '$baseUrl/api',
        ),
        throwsA(isA<LegadoJsException>()),
      );
    });

    test('loginCheckJs 内可调用 getStrResponse 重放请求', () async {
      final engine = LegadoSourceEngine.instance;
      final response = await engine.fetch(
        withLoginCheck(
          "var r = java.getStrResponse(source.bookSourceUrl + '/a'); "
          'r.body();',
        ),
        '$baseUrl/api',
      );
      expect(response.body, 'A');
    });
  });

  group('文件 API 与 Jsoup.connect', () {
    test('downloadFile / readFile / writeFile / deleteFile 与沙箱限制', () async {
      final dir = Directory.systemTemp.createTempSync('legado_files_test_');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final result = await runJs(
        r'''
(function () {
  var p = String(java.downloadFile(base + '/bytes'));
  var bytes = java.readFile(p);
  var summary = bytes.length + ':' + bytes[0] + ':' + bytes[3];
  var deleted = java.deleteFile(p);
  var gone = false;
  try { java.readFile(p); } catch (e) { gone = true; }
  var blocked = false;
  try { java.readFile('/etc/passwd'); } catch (e) { blocked = true; }
  var written = java.writeFile('note.txt', 'hello');
  var text = java.bytesToStr(java.readFile('note.txt'));
  return summary + '|' + deleted + ':' + gone + ':' + blocked + ':' +
    written + ':' + text;
})()
''',
        bindings: {'base': baseUrl},
        fileDirectory: dir,
      );
      expect(result, '4:0:255|true:true:true:true:hello');
    });

    test('downloadFile 兼容十六进制内容与伪 URL 选项', () async {
      final dir = Directory.systemTemp.createTempSync('legado_files_hex_');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final result = await runJs(
        r'''
(function () {
  var p = String(java.downloadFile(
    '68656c6c6f',
    base + '/fake/test.bin,{"type":"bin"}'
  ));
  var name = p.substring(p.lastIndexOf('/') + 1);
  return name + ':' + java.bytesToStr(java.readFile(p));
})()
''',
        bindings: {'base': baseUrl},
        fileDirectory: dir,
      );
      expect(result, 'test.bin:hello');
    });

    test('importScript 拉取远程脚本文本', () async {
      final result = await runJs(
        'String(java.importScript(base + "/static/import.txt"))',
        bindings: {'base': baseUrl},
      );
      expect(result, '导入脚本内容');
    });

    test('Jsoup.connect 支持自定义 DELETE 方法与请求头', () async {
      final result = await runJs(
        r'''
(function () {
  var conn = Packages.org.jsoup.Jsoup.connect(base + '/echo');
  conn.method(Packages.org.jsoup.Connection.Method.DELETE);
  conn.header('x-test', 'abc');
  conn.ignoreContentType(true);
  conn.ignoreHttpErrors(true);
  var res = conn.execute();
  var data = JSON.parse(String(res.body()));
  return String(res.statusCode()) + ':' + data.method + ':' + data.xTest;
})()
''',
        bindings: {'base': baseUrl},
      );
      expect(result, '200:DELETE:abc');
    });
  });

  group('URLConnection / OkHttp3 / 验证码 / Socket 兼容', () {
    test('okhttp3 读取二进制字节并发送 PUT/DELETE JSON', () async {
      final result = await runJs(
        r'''
(function () {
  var cli = new Packages.okhttp3.OkHttpClient();
  var req = new Packages.okhttp3.Request.Builder()
    .url(base + '/bytes').build();
  var bytes = cli.newCall(req).execute().body().bytes();
  var mt = Packages.okhttp3.MediaType.parse('application/json');
  var rb = Packages.okhttp3.RequestBody.create(mt, '{"a":1}');
  var builder = new Packages.okhttp3.Request.Builder()
    .url(base + '/echo')
    .addHeader('X-Test', 'ok')
    .put(rb);
  var resp = cli.newCall(builder.build()).execute();
  var echo = JSON.parse(resp.body().string());
  var del = new Packages.okhttp3.Request.Builder()
    .url(base + '/echo')
    .delete(Packages.okhttp3.RequestBody.create(mt, '{"b":2}'))
    .build();
  var echo2 = JSON.parse(cli.newCall(del).execute().body().string());
  var url = Packages.okhttp3.HttpUrl.parse('https://www.example.com/a');
  return [
    bytes.length, bytes[0], bytes[3], resp.code(), echo.method,
    echo.body, echo.contentType, echo.xTest, echo2.method, echo2.body,
    url.topPrivateDomain()
  ].join('|');
})()
''',
        bindings: {'base': baseUrl},
      );
      expect(
        result,
        '4|0|255|200|PUT|{"a":1}|application/json|ok|DELETE|{"b":2}|'
        'example.com',
      );
    });

    test('java.net.URL.openConnection 支持 GET 与 POST', () async {
      final result = await runJs(
        r'''
(function () {
  var conn = new Packages.java.net.URL(base + '/echo').openConnection();
  conn.setRequestMethod('POST');
  conn.setDoOutput(true);
  conn.setRequestProperty('X-Test', 'urlconn');
  var out = conn.getOutputStream();
  out.write(new Packages.java.lang.String('{"k":"v"}').getBytes('UTF-8'));
  out.flush();
  out.close();
  var code = conn.getResponseCode();
  var stream = code >= 400 ? conn.getErrorStream() : conn.getInputStream();
  var reader = new Packages.java.io.BufferedReader(
    new Packages.java.io.InputStreamReader(stream, 'UTF-8'));
  var line = reader.readLine();
  reader.close();
  conn.disconnect();
  var data = JSON.parse(String(line));
  var getConn = new Packages.java.net.URL(base + '/head').openConnection();
  var getCode = getConn.getResponseCode();
  var getBody = new Packages.java.io.BufferedReader(
    new Packages.java.io.InputStreamReader(getConn.getInputStream(), 'UTF-8')
  ).readLine();
  return [
    code, data.method, data.body, data.xTest, getCode,
    getConn.getHeaderField('x-head'), String(getBody)
  ].join('|');
})()
''',
        bindings: {'base': baseUrl},
      );
      expect(result, '200|POST|{"k":"v"}|urlconn|200|yes|get-body');
    });

    test('java.getVerificationCode 经挂起重放调用交互处理器', () async {
      final visited = <String>[];
      final host = LegadoJsHost();
      final client = LegadoHttpClient(cookieStore: host.cookieStore);
      final runtime = LegadoQuickJsRuntime(
        host: host,
        resolver: LegadoJsNetworkResolver(
          httpClient: client,
          verificationCodeHandler: (url, _) async {
            visited.add(url);
            return url.endsWith('empty') ? '42' : 'ABCD';
          },
        ).resolve,
      );
      addTearDown(runtime.dispose);
      final result = await runtime.evaluateAsync(
        r'''
java.getVerificationCode(base + '/captcha.png') + '|' +
  java.getVerificationCode(base + '/empty')
''',
        {'base': baseUrl},
      );
      expect(result, 'ABCD|42');
      expect(visited, ['$baseUrl/captcha.png', '$baseUrl/empty']);
    });

    test('java.toNumChapter 转换中文章节号', () async {
      final result = await runJs(
        "java.toNumChapter('第十二章 测试') + '|' +"
        " java.toNumChapter('第一百零二章') + '|' + java.toString(123)",
      );
      expect(result, '第12章 测试|第102章|123');
    });

    test('java.net.Socket 经挂起重放连接本机端口', () async {
      final port = Uri.parse(baseUrl).port;
      final script =
          r'''
(function () {
  var socket = new Packages.java.net.Socket();
  var addr = new Packages.java.net.InetSocketAddress('127.0.0.1', PORT);
  socket.connect(addr, 2000);
  var ok = socket.isConnected();
  socket.close();
  return String(ok);
})()
'''
              .replaceAll('PORT', '$port');
      final result = await runJs(script);
      expect(result, 'true');
    });
  });
}
