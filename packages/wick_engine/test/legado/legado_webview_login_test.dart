import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';
import 'package:wick_engine/legado/login/legado_login_manager.dart';
import 'package:wick_engine/legado/model/book_source.dart';
import 'package:wick_engine/legado/net/analyze_url.dart';
import 'package:wick_engine/legado/net/cookie_store.dart';
import 'package:wick_engine/legado/net/legado_http_client.dart';
import 'package:wick_engine/legado/net/url_utils.dart';
import 'package:wick_engine/legado/state/legado_source_state_store.dart';
import 'package:wick_engine/legado/webview/legado_web_view_runner.dart';

import 'quickjs_test_helper.dart';

void main() {
  setUpAll(ensureQuickJsLibrary);

  late HttpServer server;
  late String baseUrl;
  final engine = LegadoSourceEngine.instance;
  late _FakeWebViewRunner runner;

  setUp(() async {
    runner = _FakeWebViewRunner();
    engine.webViewRunner = runner;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://${server.address.address}:${server.port}';
    server.listen((request) async {
      final path = request.uri.path;
      final response = request.response;
      switch (path) {
        case '/page':
          response.headers.contentType = ContentType(
            'text',
            'html',
            charset: 'utf-8',
          );
          response.write(
            '<html><head><title>标题</title></head><body>OK</body></html>',
          );
          await response.close();
        case '/login':
          response.headers.contentType = ContentType(
            'text',
            'html',
            charset: 'utf-8',
          );
          response.write('<html><body>登录页</body></html>');
          await response.close();
        case '/post-target':
          final body = await utf8.decoder.bind(request).join();
          response.headers.contentType = ContentType(
            'text',
            'html',
            charset: 'utf-8',
          );
          response.write('<html><body>POST:$body</body></html>');
          await response.close();
        case '/cookie-check':
          response.headers.contentType = ContentType.json;
          response.write(
            jsonEncode({
              'cookie': request.headers.value('cookie') ?? '',
              'xToken': request.headers.value('x-token') ?? '',
              'xBase': request.headers.value('x-base') ?? '',
            }),
          );
          await response.close();
        case '/login-api':
          response.headers.contentType = ContentType.json;
          response.write(
            jsonEncode({
              'user': request.uri.queryParameters['user'],
              'cookie': 'sid=js123; extra=1',
            }),
          );
          await response.close();
        default:
          response.statusCode = 404;
          await response.close();
      }
    });
  });

  tearDown(() async {
    engine.webViewRunner = null;
    await server.close(force: true);
  });

  LegadoBookSource makeSource({
    String? searchUrl,
    String loginUrl = '',
    String loginUi = '',
    String loginCheckJs = '',
    String header = '',
  }) {
    return LegadoBookSource.fromJson(<String, dynamic>{
      'bookSourceUrl': baseUrl,
      'bookSourceName': '测试源',
      'searchUrl': searchUrl ?? '',
      'header': header,
      'loginUrl': loginUrl,
      'loginUi': loginUi,
      'loginCheckJs': loginCheckJs,
      'enabledCookieJar': true,
    });
  }

  group('WebView 抓取', () {
    test('loginCheckJs 调用 startBrowserAwait 经 WebViewRunner 返回响应', () async {
      runner.handler = (request) =>
          LegadoWebViewResult(url: request.url, body: 'web-login-body');
      final source = makeSource(
        loginCheckJs: r'''
var r = java.startBrowserAwait(result.url(), '登录验证');
r.body();
''',
      );
      final response = await engine.fetch(source, '$baseUrl/page');
      expect(runner.requests, hasLength(1));
      expect(runner.requests.single.url, '$baseUrl/page');
      expect(runner.requests.single.title, '登录验证');
      expect(runner.requests.single.interactive, isTrue);
      expect(response.body, 'web-login-body');
    });

    test('startBrowserAwait 返回的 Cookie 同步写入 CookieStore', () async {
      runner.handler = (request) => LegadoWebViewResult(
        url: request.url,
        body: 'ok',
        cookies: const {'sid': 'web-cookie'},
      );
      final source = makeSource(
        loginCheckJs: r'''
java.startBrowserAwait(result.url(), '登录');
cookie.getCookie(source.bookSourceUrl);
''',
      );
      final response = await engine.fetch(source, '$baseUrl/page');
      expect(response.body, contains('sid=web-cookie'));
      expect(
        engine.cookieStore.getCookie(LegadoUrlUtils.subDomain(baseUrl)),
        contains('sid=web-cookie'),
      );
    });

    test('webView 请求携带 header、Cookie、webJs 并保存响应 Cookie', () async {
      final key = LegadoUrlUtils.subDomain(baseUrl);
      engine.cookieStore.setCookie(key, 'sid', 'abc');
      runner.handler = (request) => LegadoWebViewResult(
        url: '$baseUrl/page-final',
        body: '<div class="page">OK</div>',
        headers: {
          'set-cookie': ['web=1; Path=/'],
        },
      );
      final source = makeSource(header: '{"X-Test":"h"}');
      final response = await engine.fetch(
        source,
        '$baseUrl/page,{"webView":true,"webJs":"document.title","webViewDelayTime":50}',
      );
      final request = runner.requests.single;
      expect(request.url, '$baseUrl/page');
      expect(request.html, isEmpty);
      expect(request.javaScript, 'document.title');
      expect(request.delayMs, 50);
      expect(request.headers['X-Test'], 'h');
      expect(request.headers['Cookie'], contains('sid=abc'));
      expect(request.headers['User-Agent'], isNotEmpty);
      expect(response.body, '<div class="page">OK</div>');
      expect(response.url, '$baseUrl/page-final');
      expect(response.headers['set-cookie'], ['web=1; Path=/']);
      expect(engine.cookieStore.getCookie(key), contains('web=1'));
    });

    test('webView POST 先发送 HTTP POST 再把响应 HTML 交给 WebView', () async {
      runner.handler = (request) => LegadoWebViewResult(
        url: request.url,
        body: 'WEBVIEW:${request.html}',
      );
      final source = makeSource(header: '{"Content-Type":"application/json"}');
      final response = await engine.fetch(
        source,
        '$baseUrl/post-target,{"method":"POST","body":"{\\"a\\":1}","webView":true,"webJs":"document.body.innerText"}',
      );
      final request = runner.requests.single;
      expect(request.url, '$baseUrl/post-target');
      expect(request.html, contains('POST:{"a":1}'));
      expect(request.javaScript, 'document.body.innerText');
      expect(response.body, 'WEBVIEW:${request.html}');
    });

    test('未注入 WebViewRunner 时抛出未支持异常', () async {
      engine.webViewRunner = null;
      final client = LegadoHttpClient(cookieStore: LegadoCookieStore());
      final analyzeUrl = AnalyzeUrl(
        '$baseUrl/page,{"webView":true}',
        sourceKey: baseUrl,
      );
      await expectLater(
        client.request(analyzeUrl),
        throwsA(isA<LegadoWebViewUnsupportedException>()),
      );
    });

    test('java.webView 通过 JS 重放调用 WebViewRunner', () async {
      runner.handler = (request) =>
          LegadoWebViewResult(url: request.url, body: 'webview-result');
      final source = makeSource(header: '{"X-A":"1"}');
      final rule = engine.createAnalyzeRule(
        content: '',
        source: source,
        jsRuntime: engine.defaultJsRuntime,
      );
      final result = await engine.runWithJsReplay(
        () => rule.getString(
          "@js: java.webView(null, source.bookSourceUrl + '/page', 'document.title')",
        ),
      );
      expect(result, 'webview-result');
      final request = runner.requests.single;
      expect(request.url, '$baseUrl/page');
      expect(request.javaScript, 'document.title');
      expect(request.headers['X-A'], '1');
      expect(request.isRule, isFalse);
    });

    test('java.webViewGetSource 与 java.webViewGetOverrideUrl 传递嗅探参数', () async {
      runner.handler = (request) {
        return LegadoWebViewResult(
          url: request.url,
          body: request.sourceRegex != null ? 'resource-url' : 'override-url',
        );
      };
      final source = makeSource();
      final rule = engine.createAnalyzeRule(
        content: '',
        source: source,
        jsRuntime: engine.defaultJsRuntime,
      );
      final result = await engine.runWithJsReplay(
        () => rule.getString(
          "@js: java.webViewGetSource(null, source.bookSourceUrl + '/page', '', '\\\\.m3u8', true, 20) "
          "+ '|' + java.webViewGetOverrideUrl(null, source.bookSourceUrl + '/page', '', 'video', false, 30)",
        ),
      );
      expect(result, 'resource-url|override-url');
      expect(runner.requests, hasLength(2));
      final sourceReq = runner.requests[0];
      expect(sourceReq.sourceRegex, '\\.m3u8');
      expect(sourceReq.cacheFirst, isTrue);
      expect(sourceReq.delayMs, 20);
      final overrideReq = runner.requests[1];
      expect(overrideReq.overrideUrlRegex, 'video');
      expect(overrideReq.delayMs, 30);
    });

    test('@webJs 规则通过 WebView 执行并解析 JSON 数组', () async {
      final html = '<div class="item">A</div>';
      runner.handler = (request) {
        expect(request.isRule, isTrue);
        expect(request.html, html);
        expect(request.url, '$baseUrl/detail');
        expect(request.javaScript, contains('JSON.stringify'));
        return LegadoWebViewResult(
          url: request.url,
          body: jsonEncode([
            {'name': '甲', 'url': '/1'},
            {'name': '乙', 'url': '/2'},
          ]),
        );
      };
      final source = makeSource();
      final rule = engine.createAnalyzeRule(
        content: html,
        baseUrl: '$baseUrl/detail',
        source: source,
        jsRuntime: engine.defaultJsRuntime,
      );
      final items = await engine.runWithJsReplay(
        () => rule.getElements(
          '@webJs:return JSON.stringify(Array.from(document.querySelectorAll(".item")).map(e => e.textContent))',
        ),
      );
      expect(items, hasLength(2));
      expect((items.first as Map)['name'], '甲');
      expect(runner.requests, hasLength(1));
    });

    test('@webJs 规则在字符串结果中保留 WebView 返回值', () async {
      runner.handler = (request) =>
          LegadoWebViewResult(url: request.url, body: '{"name":"内容"}');
      final source = makeSource();
      final rule = engine.createAnalyzeRule(
        content: '<html></html>',
        baseUrl: '$baseUrl/detail',
        source: source,
        jsRuntime: engine.defaultJsRuntime,
      );
      final result = await engine.runWithJsReplay(
        () => rule.getString('@webJs:return JSON.stringify({name: "内容"})'),
      );
      expect(result, '{"name":"内容"}');
    });

    test('@webJs 规则未注入 WebViewRunner 时抛出未支持异常', () async {
      engine.webViewRunner = null;
      final source = makeSource();
      final rule = engine.createAnalyzeRule(
        content: '<html></html>',
        baseUrl: '$baseUrl/detail',
        source: source,
        jsRuntime: engine.defaultJsRuntime,
      );
      await expectLater(
        engine.runWithJsReplay(() => rule.getString('@webJs:return "x"')),
        throwsA(isA<LegadoWebViewUnsupportedException>()),
      );
    });
  });

  group('登录', () {
    test('识别登录方式', () {
      final manager = LegadoLoginManager();
      expect(manager.modeFor(makeSource()), LegadoLoginMode.none);
      expect(
        manager.modeFor(
          makeSource(
            loginUi:
                '[{"name":"账号","type":"text"},{"name":"登录","type":"button"}]',
          ),
        ),
        LegadoLoginMode.form,
      );
      expect(
        manager.modeFor(makeSource(loginUrl: '@js:function login(){}')),
        LegadoLoginMode.js,
      );
      expect(
        manager.modeFor(makeSource(loginUrl: '$baseUrl/login')),
        LegadoLoginMode.webView,
      );
      expect(
        manager.modeFor(makeSource(loginUrl: '$baseUrl/login', loginUi: '[]')),
        LegadoLoginMode.webView,
      );
    });

    test('解析 JSON 与 @js 登录表单', () async {
      final manager = LegadoLoginManager();
      final jsonSource = makeSource(
        loginUrl: '$baseUrl/login',
        loginUi:
            '[{"name":"账号","type":"text","default":"u"},'
            '{"name":"密码","type":"password"},{"name":"登录","type":"button"}]',
      );
      final jsonFields = await manager.parseLoginUi(jsonSource);
      expect(jsonFields.map((f) => f.name).toList(), ['账号', '密码', '登录']);
      expect(jsonFields[0].defaultValue, 'u');
      expect(jsonFields[1].isPassword, isTrue);
      expect(jsonFields[2].isButton, isTrue);

      final jsSource = makeSource(
        loginUi:
            '@js: JSON.stringify([{"name":"token","type":"password","default":"d"},'
            '{"name":"提交","type":"button"}])',
      );
      final jsFields = await manager.parseLoginUi(jsSource);
      expect(jsFields.map((f) => f.name).toList(), ['token', '提交']);
      expect(jsFields.first.defaultValue, 'd');
      expect(manager.isLoginUiV2(jsSource), isFalse);
    });

    test('v2 登录 UI 从 rows 解析字段', () async {
      final manager = LegadoLoginManager();
      final source = makeSource(
        loginUi:
            '{"version":2,"rows":[{"type":"text","name":"手机号","default":"138"},'
            '{"type":"button","name":"登录"}]}',
      );
      expect(manager.isLoginUiV2(source), isTrue);
      final fields = await manager.parseLoginUi(source);
      expect(fields.map((f) => f.name).toList(), ['手机号', '登录']);
      expect(fields.first.defaultValue, '138');
    });

    test('parseLoginUi 支持 select/toggle 选项与 viewName 求值', () async {
      final manager = LegadoLoginManager();
      final source = makeSource(
        loginUi:
            '[{"name":"模式","type":"select","chars":["A","B"],"default":"A"},'
            '{"name":"开关","type":"toggle","chars":["关","开"],"default":"关"},'
            '{"name":"发布页","type":"input","viewName":"source.bookSourceUrl"}]',
      );
      final fields = await manager.parseLoginUi(source);
      expect(fields.map((f) => f.name).toList(), ['模式', '开关', '发布页']);
      expect(fields[0].isSelect, isTrue);
      expect(fields[0].options, ['A', 'B']);
      expect(fields[1].isToggle, isTrue);
      expect(fields[1].options, ['关', '开']);
      expect(fields[2].isInput, isTrue);
      expect(fields[2].defaultValue, baseUrl);
    });

    test('runLoginAction 执行按钮动作并持久化登录信息', () async {
      final manager = LegadoLoginManager();
      final source = makeSource(
        loginUrl:
            '<js>function saveIt() { '
            "source.putLoginInfo(JSON.stringify({saved: result.input})); }</js>",
        loginUi:
            '[{"name":"input","type":"text","default":""},'
            '{"name":"保存","type":"button","action":"saveIt()"}]',
      );
      await manager.runLoginAction(source, 'saveIt()', info: {'input': 'abc'});
      final bindings = engine.sourceBindingsFor(source);
      expect(bindings['loginInfo'], jsonEncode({'saved': 'abc'}));
    });

    test('applyLoginData 合并 upLoginData 传入的数据', () async {
      final manager = LegadoLoginManager();
      final source = makeSource();
      manager.saveLoginInfo(source, {'a': '1'});
      manager.applyLoginData(source, {'b': '2', '状态': '已登录'});
      final info =
          jsonDecode(engine.sourceBindingsFor(source)['loginInfo'] as String)
              as Map;
      expect(info['a'], '1');
      expect(info['b'], '2');
      expect(info['状态'], '已登录');
    });

    test('loginInfoFor 用表单默认值初始化并保存', () async {
      final manager = LegadoLoginManager();
      final source = makeSource(
        loginUi:
            '[{"name":"账号","type":"text","default":"user"},'
            '{"name":"密码","type":"password","default":"pwd"}]',
      );
      final info = await manager.loginInfoFor(source);
      expect(info, {'账号': 'user', '密码': 'pwd'});
      expect(
        engine.sourceBindingsFor(source)['loginInfo'],
        jsonEncode({'账号': 'user', '密码': 'pwd'}),
      );
      final again = await manager.loginInfoFor(source);
      expect(again, {'账号': 'user', '密码': 'pwd'});
    });

    test('JS 登录可调用 java.ajax 并保存 Header、Cookie 与登录信息', () async {
      final manager = LegadoLoginManager();
      final source = makeSource(
        header: '{"X-Base":"base"}',
        loginUrl:
            '<js>function login() { '
            "var r = JSON.parse(java.ajax(source.bookSourceUrl + '/login-api?user=' + result.user)); "
            "source.putLoginHeader(JSON.stringify({'X-Token': 'tok-' + result.user, 'Cookie': r.cookie})); "
            'source.putLoginInfo(JSON.stringify(result)); }</js>',
        loginUi: '[{"name":"user","type":"text","default":""}]',
      );
      await manager.login(source, info: {'user': 'alice'});

      final bindings = engine.sourceBindingsFor(source);
      expect(bindings['loginHeader'], contains('X-Token'));
      expect(bindings['loginInfo'], contains('alice'));
      expect(
        engine.cookieStore.getCookie(LegadoUrlUtils.subDomain(baseUrl)),
        contains('sid=js123'),
      );
      final state = engine.sourceStateStore.get(baseUrl);
      expect(state.loginHeader, contains('X-Token'));
      expect(state.loginInfo, contains('alice'));

      final response = await engine.fetch(source, '$baseUrl/cookie-check');
      final data = jsonDecode(response.body) as Map;
      expect(data['cookie'], contains('sid=js123'));
      expect(data['xToken'], 'tok-alice');
      expect(data['xBase'], 'base');
    });

    test('saveLoginHeader 应用登录 Header 并在 logout 后清理', () async {
      final manager = LegadoLoginManager();
      final source = makeSource(header: '{"X-Base":"base"}');
      manager.saveLoginHeader(source, {
        'X-Token': 'login-token',
        'Cookie': 'sid=login',
      });
      expect(engine.headerFor(source), contains('login-token'));
      expect(engine.headerFor(source), contains('X-Base'));

      var response = await engine.fetch(source, '$baseUrl/cookie-check');
      var data = jsonDecode(response.body) as Map;
      expect(data['cookie'], contains('sid=login'));
      expect(data['xToken'], 'login-token');

      manager.saveLoginInfo(source, {'user': 'a'});
      manager.logout(source);
      expect(
        engine.sourceBindingsFor(source).containsKey('loginHeader'),
        isFalse,
      );
      expect(
        engine.sourceBindingsFor(source).containsKey('loginInfo'),
        isFalse,
      );
      expect(
        engine.cookieStore.getCookie(LegadoUrlUtils.subDomain(baseUrl)),
        isEmpty,
      );

      response = await engine.fetch(source, '$baseUrl/cookie-check');
      data = jsonDecode(response.body) as Map;
      expect(data['cookie'], isEmpty);
      expect(data['xToken'], isEmpty);
    });

    test('WebView 登录请求合并书源 Header 与已保存 Cookie', () async {
      final manager = LegadoLoginManager();
      final source = makeSource(
        header: '{"X-Base":"base"}',
        loginUrl: '$baseUrl/login',
      );
      manager.saveCookies(source, {'sid': 'web-cookie', 'uid': '1'});
      final request = manager.webViewLoginRequest(source);
      expect(request.url, '$baseUrl/login');
      expect(request.headers['X-Base'], 'base');
      expect(request.headers['Cookie'], contains('sid=web-cookie'));
      expect(request.headers['Cookie'], contains('uid=1'));
      expect(request.headers['User-Agent'], isNotEmpty);
    });

    test('书源状态存储支持文件持久化', () async {
      final dir = await Directory.systemTemp.createTemp('legado_state_');
      try {
        final file = File('${dir.path}/state.json');
        final store = LegadoSourceStateStore(storageFile: file);
        store.save(
          'https://example.com',
          LegadoSourceState(
            variable: '{"a":"1"}',
            loginHeader: '{"X-Token":"t"}',
            loginInfo: '{"user":"u"}',
          ),
        );
        final loaded = LegadoSourceStateStore(storageFile: file);
        final state = loaded.get('https://example.com');
        expect(state.variable, '{"a":"1"}');
        expect(state.loginHeader, '{"X-Token":"t"}');
        expect(state.loginInfo, '{"user":"u"}');

        loaded.remove('https://example.com');
        final empty = LegadoSourceStateStore(storageFile: file);
        expect(empty.get('https://example.com').isEmpty, isTrue);
      } finally {
        await dir.delete(recursive: true);
      }
    });
  });

  group('AnalyzeUrl 选项', () {
    test('解析 webView 相关选项', () {
      final url = AnalyzeUrl(
        '$baseUrl/page,{"webView":true,"webJs":"document.title","webViewDelayTime":120}',
        sourceKey: baseUrl,
      );
      expect(url.useWebView, isTrue);
      expect(url.webJs, 'document.title');
      expect(url.webViewDelayTime, 120);
    });
  });
}

class _FakeWebViewRunner implements LegadoWebViewRunner {
  final List<LegadoWebViewRequest> requests = [];
  LegadoWebViewResult Function(LegadoWebViewRequest request)? handler;

  @override
  Future<LegadoWebViewResult> load(LegadoWebViewRequest request) async {
    requests.add(request);
    final callback = handler;
    if (callback != null) return callback(request);
    return LegadoWebViewResult(url: request.url, body: 'default-body');
  }
}
