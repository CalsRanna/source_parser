import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wick_engine/legado/interaction/legado_interaction_scope.dart';
import 'package:wick_engine/legado/js/legado_js_host.dart';
import 'package:wick_engine/legado/js/legado_js_runner.dart';
import 'package:wick_engine/legado/js/quickjs_js_runtime.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';
import 'package:wick_engine/legado/model/book_source.dart';
import 'package:wick_engine/legado/model/source.dart';
import 'package:wick_engine/legado/net/legado_http_client.dart';
import 'package:wick_engine/legado/rule/js_runtime.dart';
import 'package:wick_engine/legado/webview/legado_web_view_runner.dart';

import 'quickjs_test_helper.dart';

void main() {
  setUpAll(ensureQuickJsLibrary);

  group('LegadoInteractionScope', () {
    test('默认允许交互，run(interactive: false) 内拦截并上报 UI 动作', () {
      expect(LegadoInteractionScope.current.isInteractive, isTrue);

      final blocked = <LegadoInteractionRequest>[];
      LegadoInteractionScope.run(
        () {
          expect(LegadoInteractionScope.current.isInteractive, isFalse);
          LegadoInteractionScope.current.report(
            kind: LegadoInteractionKind.login,
            sourceKey: 'https://a.example',
            sourceName: 'A',
          );
        },
        interactive: false,
        onBlocked: blocked.add,
      );
      expect(blocked.single.kind, LegadoInteractionKind.login);
      expect(blocked.single.sourceKey, 'https://a.example');
      // 退出作用域后恢复默认。
      expect(LegadoInteractionScope.current.isInteractive, isTrue);
    });

    test('非交互模式下 JS 宿主的 Toast/登录/浏览器动作不派发', () {
      final actions = <String>[];
      final host = LegadoJsHost();
      host.uiHandler = (action, params) => actions.add(action);
      final runtime = LegadoQuickJsRuntime(host: host);
      addTearDown(runtime.dispose);
      final source = <String, Object?>{
        'bookSourceUrl': 'https://a.example',
        'bookSourceName': 'A源',
        'enabledCookieJar': false,
      };
      const script = r'''
(function () {
  java.toast('提示');
  java.startBrowser('https://a.example/browser', '浏览器');
  java.open('login', 'https://a.example/login', '登录');
  java.open('search', '关键词');
})()
''';

      final blocked = <LegadoInteractionRequest>[];
      LegadoInteractionScope.run(
        () => runtime.evaluate(script, {'source': source}),
        interactive: false,
        onBlocked: blocked.add,
      );
      expect(actions, isEmpty);
      expect(
        blocked.map((item) => item.kind).toList(),
        [LegadoInteractionKind.browser, LegadoInteractionKind.login],
      );
      expect(blocked.first.sourceName, 'A源');
      expect(blocked.first.sourceKey, 'https://a.example');

      // 交互模式下照常派发给 UI 回调。
      runtime.evaluate(script, {'source': source});
      expect(actions, ['toast', 'startBrowser', 'open', 'open']);
    });

    test('非交互模式下浏览器与验证码请求被拦截并上报', () async {
      final host = LegadoJsHost();
      final client = LegadoHttpClient(cookieStore: host.cookieStore);
      var browserCalls = 0;
      var captchaCalls = 0;
      final resolver = LegadoJsNetworkResolver(
        httpClient: client,
        webViewRunner: _CountingWebViewRunner((request) async {
          browserCalls++;
          return LegadoWebViewResult(url: request.url, body: 'ok');
        }),
        verificationCodeHandler: (url, _) async {
          captchaCalls++;
          return '1234';
        },
      );
      final sourceData = <String, Object?>{
        'bookSourceUrl': 'https://b.example',
        'bookSourceName': 'B源',
      };

      final browserBlocked = <LegadoInteractionRequest>[];
      final browserData = await LegadoInteractionScope.run(
        () => resolver.resolve(
          const LegadoJsPendingRequest(
            id: 'browser:1',
            kind: 'browser',
            params: {'url': 'https://b.example/login'},
          ),
          _ScopedHost(host, sourceData),
        ),
        interactive: false,
        onBlocked: browserBlocked.add,
      );
      expect(browserCalls, 0);
      expect(browserBlocked.single.kind, LegadoInteractionKind.browser);
      expect(browserBlocked.single.url, 'https://b.example/login');
      expect(browserData['statusCode'], 0);
      expect(browserData['message'], contains('需要登录或网页验证'));

      final captchaBlocked = <LegadoInteractionRequest>[];
      final captchaData = await LegadoInteractionScope.run(
        () => resolver.resolve(
          const LegadoJsPendingRequest(
            id: 'verificationCode:1',
            kind: 'verificationCode',
            params: {'url': 'https://b.example/captcha.png'},
          ),
          _ScopedHost(host, sourceData),
        ),
        interactive: false,
        onBlocked: captchaBlocked.add,
      );
      expect(captchaCalls, 0);
      expect(captchaBlocked.single.kind, LegadoInteractionKind.captcha);
      expect(captchaData['code'], '');

      // 交互模式下正常调用处理器。
      await resolver.resolve(
        const LegadoJsPendingRequest(
          id: 'browser:2',
          kind: 'browser',
          params: {'url': 'https://b.example/login'},
        ),
        _ScopedHost(host, sourceData),
      );
      await resolver.resolve(
        const LegadoJsPendingRequest(
          id: 'verificationCode:2',
          kind: 'verificationCode',
          params: {'url': 'https://b.example/captcha.png'},
        ),
        _ScopedHost(host, sourceData),
      );
      expect(browserCalls, 1);
      expect(captchaCalls, 1);
    });
  });

  group('LegadoSourceEngine.search interactive', () {
    late HttpServer server;
    late String baseUrl;
    final engine = LegadoSourceEngine.instance;
    late _CountingWebViewRunner runner;

    setUp(() async {
      runner = _CountingWebViewRunner(
        (request) async => LegadoWebViewResult(url: request.url, body: 'done'),
      );
      engine.webViewRunner = runner;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseUrl = 'http://${server.address.address}:${server.port}';
      server.listen((request) async {
        final response = request.response;
        response.headers.contentType = ContentType(
          'text',
          'html',
          charset: 'utf-8',
        );
        response.write('<div class="item"><span class="name">元夕</span></div>');
        await response.close();
      });
    });

    tearDown(() async {
      engine.webViewRunner = null;
      await server.close(force: true);
    });

    Map<String, dynamic> sourceJson({String loginCheckJs = ''}) {
      return <String, dynamic>{
        'bookSourceUrl': baseUrl,
        'bookSourceName': '交互测试源',
        'searchUrl': '$baseUrl/search?key={{key}}',
        'ruleSearch': <String, dynamic>{
          'bookList': 'class.item',
          'name': 'class.name@text',
          'bookUrl': 'class.item@href',
        },
        'loginCheckJs': loginCheckJs,
      };
    }

    test('交互式搜索正常拉起 WebView 并解析结果', () async {
      final json = sourceJson(
        loginCheckJs:
            'java.startBrowserAwait(result.url(), "登录"); result.body();',
      );
      final source = _toSource(json);
      final books = await engine.search(source, '元夕');
      expect(runner.requests, hasLength(1));
      expect(runner.requests.single.interactive, isTrue);
      expect(books, hasLength(1));
    });

    test('interactive: false 时不拉起 WebView 并上报被拦截书源', () async {
      final json = sourceJson(
        loginCheckJs:
            'java.startBrowserAwait(result.url(), "登录"); result.body();',
      );
      final source = _toSource(json);
      final blocked = <LegadoInteractionRequest>[];
      final books = await engine.search(
        source,
        '元夕',
        interactive: false,
        onInteractionBlocked: blocked.add,
      );
      expect(runner.requests, isEmpty);
      expect(
        blocked.map((item) => item.kind).toList(),
        [LegadoInteractionKind.browser],
      );
      expect(blocked.single.sourceName, '交互测试源');
      expect(blocked.single.sourceKey, baseUrl);
      // 被拦截时 WebView 返回空响应，登录检测脚本不会得到新内容。
      expect(books, hasLength(1));
    });

    test('interactive: false 且 loginCheckJs 依赖验证码时返回空验证码', () async {
      final json = sourceJson(
        loginCheckJs: r'''
var code = java.getVerificationCode(result.url() + '/captcha.png');
if (code.length === 0) throw new Error('需要验证码');
result.body();
''',
      );
      final source = _toSource(json);
      final blocked = <LegadoInteractionRequest>[];
      await expectLater(
        engine.search(
          source,
          '元夕',
          interactive: false,
          onInteractionBlocked: blocked.add,
        ),
        throwsA(isA<Object>()),
      );
      expect(blocked.map((item) => item.kind), [LegadoInteractionKind.captcha]);
    });
  });
}

class _ScopedHost extends LegadoJsHost {
  _ScopedHost(LegadoJsHost delegate, Map<String, Object?> source)
    : super(cookieStore: delegate.cookieStore) {
    pushScope('source', source);
  }
}

class _CountingWebViewRunner implements LegadoWebViewRunner {
  final List<LegadoWebViewRequest> requests = [];
  final Future<LegadoWebViewResult> Function(LegadoWebViewRequest request)
  _handler;

  _CountingWebViewRunner(this._handler);

  @override
  Future<LegadoWebViewResult> load(LegadoWebViewRequest request) {
    requests.add(request);
    return _handler(request);
  }
}

Source _toSource(Map<String, dynamic> json) {
  final legado = LegadoBookSource.fromJson(json);
  return Source()
    ..name = legado.bookSourceName
    ..url = legado.bookSourceUrl
    ..rawSource = jsonEncode(json);
}
