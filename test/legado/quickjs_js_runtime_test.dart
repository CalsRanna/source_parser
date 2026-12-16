import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as dom;
import 'package:source_parser/legado/js/legado_js_cache.dart';
import 'package:source_parser/legado/js/legado_js_host.dart';
import 'package:source_parser/legado/js/quickjs_js_runtime.dart';
import 'package:source_parser/legado/net/analyze_url.dart';
import 'package:source_parser/legado/net/cookie_store.dart';
import 'package:source_parser/legado/rule/analyze_rule.dart';
import 'package:source_parser/legado/rule/js_runtime.dart';

import 'quickjs_test_helper.dart';

void main() {
  setUpAll(ensureQuickJsLibrary);

  group('LegadoQuickJsRuntime 基础执行', () {
    late LegadoQuickJsRuntime runtime;

    setUp(() {
      runtime = LegadoQuickJsRuntime(host: LegadoJsHost());
    });

    tearDown(() {
      runtime.dispose();
    });

    test('执行完整脚本、函数与循环', () {
      expect(runtime.evaluate('1 + 2', {}), 3);
      expect(
        runtime.evaluate(
          'var a = [1, 2, 3]; a.map(x => x * 2).join(",")',
          {},
        ),
        '2,4,6',
      );
      expect(
        runtime.evaluate(
          'var s = ""; for (var i = 0; i < 3; i++) { s += i; } s',
          {},
        ),
        '012',
      );
      expect(runtime.evaluate(r'JSON.parse("{\"a\":1}").a', {}), 1);
      expect(
        runtime.evaluate('(function () { return "ok"; })()', {}),
        'ok',
      );
      expect(
        runtime.evaluate(
          'result.split(",").map(function (x) { return x.trim(); }).join("|")',
          {'result': 'a, b ,c'},
        ),
        'a|b|c',
      );
    });

    test('绑定变量与对象/数组转换', () {
      expect(
        runtime.evaluate('baseUrl + "/x"', {'baseUrl': 'http://a'}),
        'http://a/x',
      );
      expect(
        runtime.evaluate(
          'obj.a + obj.list[1] + obj.nested.name',
          {
            'obj': {
              'a': 1,
              'list': [2, 3],
              'nested': {'name': '元夕'},
            },
          },
        ),
        '4元夕',
      );
      expect(runtime.evaluate('typeof foo', {'foo': 1}), 'number');
      expect(runtime.evaluate('typeof foo', {}), 'undefined');
      expect(runtime.evaluate('page + 1', {'page': 2}), 3);
    });

    test('JS 错误转换为 LegadoJsException', () {
      expect(
        () => runtime.evaluate('throw new Error("boom")', {}),
        throwsA(
          isA<LegadoJsException>().having(
            (e) => e.message,
            'message',
            contains('boom'),
          ),
        ),
      );
      expect(
        () => runtime.evaluate('unknownValue.foo', {}),
        throwsA(isA<LegadoJsException>()),
      );
    });

    test('不支持的 java 方法抛出 LegadoJsUnsupportedException', () {
      expect(
        () => runtime.evaluate('java.unknownMethod()', {}),
        throwsA(isA<LegadoJsUnsupportedException>()),
      );
      expect(
        () => runtime.evaluate('source.unknownMethod()', {'source': {}}),
        throwsA(isA<LegadoJsException>()),
      );
    });

    test('原生库可用时不回退', () {
      runtime.evaluate('1', {});
      expect(runtime.isEngineAvailable, isTrue);
    });
  });

  group('java.* 编码与加解密', () {
    late LegadoQuickJsRuntime runtime;

    setUp(() {
      runtime = LegadoQuickJsRuntime(host: LegadoJsHost());
    });

    tearDown(() {
      runtime.dispose();
    });

    test('md5 / base64 / hex / url 编码', () {
      expect(runtime.evaluate('java.md5Encode("hello")', {}),
          '5d41402abc4b2a76b9719d911017c592');
      expect(runtime.evaluate('java.md5Encode16("hello")', {}),
          'bc4b2a76b9719d91');
      expect(runtime.evaluate('java.base64Encode("中文")', {}), '5Lit5paH');
      expect(runtime.evaluate('java.base64Decode("5Lit5paH")', {}), '中文');
      expect(
          runtime.evaluate('java.base64Decode("1tDOxA==", "gbk")', {}), '中文');
      expect(runtime.evaluate('java.hexEncodeToString("AB")', {}), '4142');
      expect(runtime.evaluate('java.hexDecodeToString("e4b8ad")', {}), '中');
      expect(
        runtime.evaluate(
            'json = java.hexDecodeToByteArray("e4b8ad"); '
            'java.bytesToStr(json)',
            {}),
        '中',
      );
      expect(
        runtime.evaluate('java.bytesToStr(java.strToBytes("中"))', {}),
        '中',
      );
      expect(
        runtime.evaluate('java.encodeURI("a b+中")', {}),
        'a+b%2B%E4%B8%AD',
      );
    });

    test('摘要与 HMAC', () {
      expect(
        runtime.evaluate('java.digestHex("abc", "SHA-256")', {}),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      expect(
        runtime.evaluate('java.digestHex("abc", "MD5")', {}),
        '900150983cd24fb0d6963f7d28e17f72',
      );
      expect(
        runtime.evaluate('java.digestBase64Str("abc", "MD5")', {}),
        'kAFQmDzST7DWlj99KOF/cg==',
      );
      expect(
        runtime.evaluate(
          'java.HMacHex("data", "HmacSHA256", "key")',
          {},
        ),
        '5031fe3d989c6d1537a013fa6e739da23463fdaec3b70137d828e36ace221bd0',
      );
      expect(
        runtime.evaluate(
          'java.HMacBase64("data", "HmacSHA256", "key")',
          {},
        ),
        'UDH+PZicbRU3oBP6bnOdojRj/a7DtwE32Cjjas4iG9A=',
      );
    });

    test('AES CBC/ECB 加解密对照 OpenSSL 结果', () {
      expect(
        runtime.evaluate(
          'java.createSymmetricCrypto('
          '"AES/CBC/PKCS7Padding", "0123456789abcdef", "abcdef0123456789")'
          '.encryptBase64("hello legado")',
          {},
        ),
        'vJ5ACeBMmCz2biliGgiqvw==',
      );
      expect(
        runtime.evaluate(
          'java.createSymmetricCrypto('
          '"AES/CBC/PKCS7Padding", "0123456789abcdef", "abcdef0123456789")'
          '.decryptStr("vJ5ACeBMmCz2biliGgiqvw==")',
          {},
        ),
        'hello legado',
      );
      expect(
        runtime.evaluate(
          'java.createSymmetricCrypto('
          '"AES/ECB/PKCS5Padding", "0123456789abcdef")'
          '.encryptBase64("hello legado")',
          {},
        ),
        'vQ9StDfFMCriPuMLOCgjFQ==',
      );
      expect(
        runtime.evaluate(
          'java.createSymmetricCrypto('
          '"AES/CBC/PKCS7Padding", "0123456789abcdef")'
          '.setIv("abcdef0123456789").decryptStr("vJ5ACeBMmCz2biliGgiqvw==")',
          {},
        ),
        'hello legado',
      );
      // Hex 输入与输出。
      expect(
        runtime.evaluate(
          'var c = java.createSymmetricCrypto('
          '"AES/ECB/PKCS5Padding", "0123456789abcdef"); '
          'var h = c.encryptHex("hello legado"); '
          'c.decryptStr(h)',
          {},
        ),
        'hello legado',
      );
    });

    test('旧版 aes* 接口与 base64 参数变体', () {
      final result = runtime.evaluate(
        'java.aesEncodeArgsBase64Str('
        '"hello legado",'
        '"MDEyMzQ1Njc4OWFiY2RlZg==",'
        '"CBC",'
        '"PKCS5Padding",'
        '"YWJjZGVmMDEyMzQ1Njc4OQ==")',
        {},
      );
      expect(result, 'vJ5ACeBMmCz2biliGgiqvw==');
      expect(
        runtime.evaluate(
          'java.aesDecodeArgsBase64Str('
          '"vJ5ACeBMmCz2biliGgiqvw==",'
          '"MDEyMzQ1Njc4OWFiY2RlZg==",'
          '"CBC",'
          '"PKCS5Padding",'
          '"YWJjZGVmMDEyMzQ1Njc4OQ==")',
          {},
        ),
        'hello legado',
      );
      expect(
        runtime.evaluate(
          'java.aesEncodeToBase64String('
          '"hello legado", "0123456789abcdef", '
          '"AES/CBC/PKCS7Padding", "abcdef0123456789")',
          {},
        ),
        'vJ5ACeBMmCz2biliGgiqvw==',
      );
      expect(
        runtime.evaluate(
          'java.aesDecodeToString('
          '"vJ5ACeBMmCz2biliGgiqvw==", "0123456789abcdef", '
          '"AES/CBC/PKCS7Padding", "abcdef0123456789")',
          {},
        ),
        'hello legado',
      );
    });

    test('DES 与 3DES 加解密往返', () {
      expect(
        runtime.evaluate(
          'var c = java.createSymmetricCrypto('
          '"DES/CBC/PKCS5Padding", "12345678", "12345678"); '
          'c.decryptStr(c.encryptBase64("hello legado"))',
          {},
        ),
        'hello legado',
      );
      expect(
        runtime.evaluate(
          'var c = java.createSymmetricCrypto('
          '"DESede/CBC/PKCS5Padding", "123456789012345678901234", "12345678"); '
          'c.decryptStr(c.encryptBase64("hello legado"))',
          {},
        ),
        'hello legado',
      );
      expect(
        runtime.evaluate(
          'var data = java.tripleDESEncodeBase64Str('
          '"hello legado", "123456789012345678901234", '
          '"CBC", "PKCS5Padding", "12345678"); '
          'java.tripleDESDecodeStr('
          'data, "123456789012345678901234", '
          '"CBC", "PKCS5Padding", "12345678")',
          {},
        ),
        'hello legado',
      );
    });

    test('htmlFormat 清理标签并保留补全后的图片地址', () {
      final formatted = runtime.evaluate(
        'java.htmlFormat("<p>第一段&nbsp;文本</p><img src=\\"img/1.jpg\\">", '
        '"http://example.com/book/1")',
        {},
      ) as String;
      expect(formatted, contains('第一段 文本'));
      expect(formatted, isNot(contains('<p>')));
      expect(
          formatted, contains('<img src="http://example.com/book/img/1.jpg">'));
    });

    test('时间与 UUID', () {
      expect(runtime.evaluate('java.timeFormat(0)', {}), '1970-01-01 00:00:00');
      expect(
        runtime.evaluate('java.timeFormatUTC(0, "yyyy-MM-dd HH:mm:ss", 8)', {}),
        '1970-01-01 08:00:00',
      );
      final uuid = runtime.evaluate('java.randomUUID()', {}) as String;
      expect(
        uuid,
        matches(RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        )),
      );
    });
  });

  group('cache / cookie / source / book / chapter', () {
    test('cache.put/get/delete 与内存缓存', () {
      final cache = LegadoJsCache();
      final runtime = LegadoQuickJsRuntime(
        host: LegadoJsHost(cache: cache),
      );
      addTearDown(runtime.dispose);
      expect(
        runtime.evaluate(
          'cache.put("k", "v"); cache.put("m", "mv"); '
          'cache.get("k") + "|" + cache.get("missing")',
          {},
        ),
        'v|undefined',
      );
      expect(
        runtime.evaluate(
            'cache.putMemory("mem", "x"); '
            'cache.getFromMemory("mem")',
            {}),
        'x',
      );
      expect(
        runtime
            .evaluate('cache.put("expire", "v", 1); cache.get("expire")', {}),
        'v',
      );
      runtime.evaluate('cache.delete("k")', {});
      expect(cache.get('k'), isNull);
      expect(cache.getFromMemory('m'), 'mv');
    });

    test('cookie 存取与替换', () {
      final store = LegadoCookieStore();
      final runtime = LegadoQuickJsRuntime(
        host: LegadoJsHost(cookieStore: store),
      );
      addTearDown(runtime.dispose);
      final url = 'http://example.com/book';
      expect(
        runtime.evaluate(
          'cookie.setCookie("$url", "a=1; b=2"); cookie.getCookie("$url")',
          {},
        ),
        'a=1; b=2',
      );
      expect(
        runtime.evaluate('cookie.getKey("$url", "b")', {}),
        '2',
      );
      runtime.evaluate('cookie.replaceCookie("$url", "b=3")', {});
      expect(
        store.getCookie('example.com'),
        'a=1; b=3',
      );
      runtime.evaluate('cookie.removeCookie("$url")', {});
      expect(store.getCookie('example.com'), '');

      final parsed =
          runtime.evaluate('cookie.cookieToMap("x=1; y=2")', {}) as Map;
      expect(parsed['x'], '1');
      expect(parsed['y'], '2');
      expect(
        runtime.evaluate('cookie.mapToCookie({"a": "1", "b": "2"})', {}),
        'a=1; b=2',
      );
    });

    test('source / book / chapter 绑定与变量', () {
      final runtime = LegadoQuickJsRuntime(host: LegadoJsHost());
      addTearDown(runtime.dispose);
      final source = <String, Object?>{
        'bookSourceUrl': 'https://example.com',
        'bookSourceName': '测试源',
        'enabledCookieJar': true,
        'header': '{"User-Agent":"UA"}',
        'variable': '{"token":"abc"}',
      };
      final book = <String, Object?>{
        'name': '元夕测试书',
        'variable': '',
      };
      final chapter = <String, Object?>{
        'title': '第一章',
        'index': 0,
      };
      final bindings = <String, Object?>{
        'source': source,
        'book': book,
        'chapter': chapter,
      };
      expect(
        runtime.evaluate(
            'source.getKey() + "|" + source.bookSourceName', bindings),
        'https://example.com|测试源',
      );
      expect(runtime.evaluate('source.get("token")', bindings), 'abc');
      expect(
        runtime.evaluate('source.getHeaderMap()["User-Agent"]', bindings),
        'UA',
      );
      runtime.evaluate('source.put("token", "xyz")', bindings);
      expect(runtime.evaluate('source.get("token")', bindings), 'xyz');
      expect(
        jsonDecode(source['variable'] as String)['token'],
        'xyz',
      );
      runtime.evaluate('source.putVariable("raw")', bindings);
      expect(source['variable'], 'raw');

      expect(
        runtime.evaluate(
          'book.putVariable("k", "v"); book.getVariable("k")',
          bindings,
        ),
        'v',
      );
      expect(
        jsonDecode(book['variable'] as String)['k'],
        'v',
      );
      expect(runtime.evaluate('book.name + ":" + chapter.title', bindings),
          '元夕测试书:第一章');
      expect(runtime.evaluate('chapter.index', bindings), 0);
    });

    test('真实书源常用兼容 API 与 Packages 互操作', () {
      final runtime = LegadoQuickJsRuntime(host: LegadoJsHost());
      addTearDown(runtime.dispose);
      final source = <String, Object?>{
        'bookSourceUrl': 'https://example.com',
        'key': 'https://example.com',
        'bookSourceName': '测试源',
        'loginUi': '@js: JSON.stringify([1, 2])',
        'variable': '{}',
      };
      final book = <String, Object?>{
        'name': '元夕测试书',
        'variable': '',
      };
      final bindings = <String, Object?>{
        'source': source,
        'book': book,
      };

      expect(
        runtime.evaluate('java.t2s("測試") + java.s2t("测试")', {}),
        '測試测试',
      );
      expect(
        runtime.evaluate(
          'java.toURL("https://example.com:8080/a/b?x=1#h").origin',
          {},
        ),
        'https://example.com:8080',
      );
      expect(runtime.evaluate('java.deviceID().length', {}), 16);
      expect(runtime.evaluate('java.androidId().length', {}), 16);
      expect(
        runtime.evaluate(
          'java.sleep(1); java.startBrowser("https://a", "t"); '
          'java.refreshExplore(); "ok"',
          {},
        ),
        'ok',
      );
      expect(
        runtime.evaluate(
          'source.getBookSourceUrl() + "|" + source.key',
          bindings,
        ),
        'https://example.com|https://example.com',
      );
      expect(
        runtime.evaluate('source.getLoginUiJs()', bindings),
        'JSON.stringify([1, 2])',
      );
      expect(
        runtime.evaluate(
          'book.putCustomVariable("k", "v"); book.getVariable("k")',
          bindings,
        ),
        'v',
      );
      expect(
        runtime.evaluate(
          'book.setUseReplaceRule(true); book.setReverseToc(true); '
          'book.setType(0); "ok"',
          bindings,
        ),
        'ok',
      );
      expect(
        runtime.evaluate(
          'var l = new Packages.java.util.ArrayList(); l.add("a"); '
          'l.add("b"); l.size() + ":" + l.get(1)',
          {},
        ),
        '2:b',
      );
      expect(
        runtime.evaluate(
          'var m = new Packages.java.util.HashMap(); m.put("a", 1); '
          'm.get("a") + ":" + m.containsKey("a")',
          {},
        ),
        '1:true',
      );
      expect(
        runtime.evaluate(
          'var s = new Packages.java.lang.String("你好"); '
          'java.bytesToStr(s.getBytes("UTF-8"))',
          {},
        ),
        '你好',
      );
    });

    test('java.get / java.put 通过规则桥访问 AnalyzeRule', () {
      final runtime = LegadoQuickJsRuntime(host: LegadoJsHost());
      addTearDown(runtime.dispose);
      final rule = AnalyzeRule(
        content: '<ul><li>a</li><li>b</li></ul>',
        jsRuntime: runtime,
      );
      rule.put('key', 'value');
      expect(rule.getString('@js: java.get("key")'), 'value');
      expect(
        rule.getString('@js: java.put("k2", "v2"); java.get("k2")'),
        'v2',
      );
      expect(
        rule.getString('@js: java.getStringList("tag.li@text").join(",")'),
        'a,b',
      );
      expect(
        rule.getString('@js: java.getString("tag.li@text")'),
        'a\nb',
      );
    });
  });

  group('AnalyzeRule / AnalyzeUrl 使用 QuickJS', () {
    late LegadoQuickJsRuntime runtime;

    setUp(() {
      runtime = LegadoQuickJsRuntime(host: LegadoJsHost());
    });

    tearDown(() {
      runtime.dispose();
    });

    test('@js 规则执行脚本与 java 函数', () {
      final rule = AnalyzeRule(
        content: 'alpha,beta,gamma',
        jsRuntime: runtime,
      );
      expect(
        rule.getString(
          '@js: var parts = result.split(",").map(function (s) { '
          'return s.toUpperCase(); }); parts.join("-")',
        ),
        'ALPHA-BETA-GAMMA',
      );
      expect(
        rule.getString('@js: java.md5Encode(result)'),
        '5abce4403d9b7e539bf6bb6b3cd34c72',
      );
    });

    test('AnalyzeUrl 的 @js 与 {{}} 使用 QuickJS', () {
      final url = AnalyzeUrl(
        'https://example.com/search?q={{key}}&p={{page}}',
        key: '元夕',
        page: 2,
        jsRuntime: runtime,
      );
      expect(
        url.requestUrl,
        'https://example.com/search?q=%E5%85%83%E5%A4%95&p=2',
      );

      final jsUrl = AnalyzeUrl(
        '@js: "https://example.com/list/" + page + ".html"',
        page: 3,
        jsRuntime: runtime,
      );
      expect(jsUrl.url, 'https://example.com/list/3.html');

      final optionUrl = AnalyzeUrl(
        'https://example.com/api',
        jsRuntime: runtime,
      );
      expect(optionUrl.url, 'https://example.com/api');
    });
  });

  group('Packages.org.jsoup 兼容', () {
    late LegadoQuickJsRuntime runtime;

    setUp(() {
      runtime = LegadoQuickJsRuntime(host: LegadoJsHost());
    });

    tearDown(() {
      runtime.dispose();
    });

    test('解析、选择器、伪类与实体解码', () {
      final result = runtime.evaluate(r'''
(function () {
  var html = '<html><head><title>测试页</title></head><body>' +
    '<div class="a" id="main"><p data-x="1">Hello <b>World</b></p>' +
    '<p>第二段</p><a href="/next" class="link">下一页</a></div>' +
    '<ul id="list"><li>A</li><li>B</li></ul>' +
    '<div class="b"><span id="B_1">1,xx</span></div>' +
    '<div class="b"><span id="B_2">0,xx</span></div></body></html>';
  var d = Packages.org.jsoup.Jsoup.parse(html, 'https://example.com/dir/page.html');
  var out = {};
  out.title = d.title();
  out.ps = d.select('div.a p').size();
  out.firstText = d.select('div.a p').first().text();
  out.attr = d.select('div.a p').get(0).attr('data-x');
  out.abs = d.select('a').first().absUrl('href');
  out.contains = d.select('p:contains(第二)').size();
  out.matches = d.select('p:matches(^Hello)').size();
  out.matchesOwn = d.select('a:matchesOwn(下一页)').size();
  out.has = d.select('div:has(a.link)').size();
  out.eq = d.select('li:eq(1)').text();
  out.first = d.select('li:first').text();
  out.last = d.select('li:last').text();
  out.gt = d.select('li:gt(0)').size();
  out.lt = d.select('li:lt(1)').text();
  out.child = d.select('div.a > p').size();
  out.adjacent = d.select('p + p').text();
  out.sibling = d.select('p ~ a').size();
  out.not = d.select('li:not(:first-child)').text();
  out.attrRegex = d.select('a[href~=^/ne]').size();
  out.attrPrefix = d.select('a[href^=/next]').size();
  out.byClass = d.getElementsByClass('link').size();
  out.byId = d.getElementById('list').select('li').size();
  out.body = d.body().select('p').size();
  out.global = typeof org.jsoup.Jsoup.parse === 'function' &&
    typeof Jsoup.parse === 'function';
  out.unescape = Packages.org.jsoup.parser.Parser.unescapeEntities(
    '&amp;&lt;&#20013;&#x6587;');
  out.toArray = d.select('li').toArray().map(function (e) {
    return e.text();
  }).join(',');
  out.hasContains = d.select('div.b:has(span:contains(1,))').toArray()
    .map(function (e) { return e.select('span').attr('id'); }).join(',');
  out.notHas = d.select('div.b:not(:has(span#B_2))').size();
  out.containsOwn = d.select('p:containsOwn(Hello)').size();
  return JSON.stringify(out);
})()
''', {});
      final data = jsonDecode(result as String) as Map;
      expect(data['title'], '测试页');
      expect(data['ps'], 2);
      expect(data['firstText'], 'Hello World');
      expect(data['attr'], '1');
      expect(data['abs'], 'https://example.com/next');
      expect(data['contains'], 1);
      expect(data['matches'], 1);
      expect(data['matchesOwn'], 1);
      expect(data['has'], 1);
      expect(data['eq'], 'B');
      expect(data['first'], 'A');
      expect(data['last'], 'B');
      expect(data['gt'], 1);
      expect(data['lt'], 'A');
      expect(data['child'], 2);
      expect(data['adjacent'], '第二段');
      expect(data['sibling'], 1);
      expect(data['not'], 'B');
      expect(data['attrRegex'], 1);
      expect(data['attrPrefix'], 1);
      expect(data['byClass'], 1);
      expect(data['byId'], 2);
      expect(data['body'], 2);
      expect(data['global'], true);
      expect(data['unescape'], '&<中文');
      expect(data['toArray'], 'A,B');
      expect(data['hasContains'], 'B_1');
      expect(data['notHas'], 1);
      expect(data['containsOwn'], 1);
    });

    test('Jsoup 元素可传入 JS 并返回为 Dart DOM 元素', () {
      final rule = AnalyzeRule(
        content: '<div class="x"><p>内容</p></div>',
        jsRuntime: runtime,
      );
      final evaluated = rule.evalJS(
        "typeof result.select + ':' + result.select('p').first().text()",
        rule.getElement('class.x'),
      );
      expect(evaluated, 'function:内容');

      final result = rule.evalJS(r'''
(function () {
  var doc = Packages.org.jsoup.Jsoup.parse(
    '<ul><li data-id="1">甲</li><li data-id="2">乙</li></ul>');
  return doc.select('li');
})()
''', null);
      expect(result, isA<List>());
      final list = result as List;
      expect(list.length, 2);
      expect(list.first, isA<dom.Element>());
      expect((list.first as dom.Element).localName, 'li');
      rule.setContent(list.first);
      expect(rule.getString('text'), '甲');
      expect(rule.getString('@data-id'), '1');
    });

    test('Java ArrayList 返回 Jsoup 元素列表时还原为 Dart 列表', () {
      final rule = AnalyzeRule(
        content: '',
        jsRuntime: runtime,
      );
      final result = rule.evalJS(r'''
(function () {
  var doc = Packages.org.jsoup.Jsoup.parse(
    '<ul><li><a href="/a">甲</a></li><li><a href="/b">乙</a></li></ul>');
  var out = new Packages.java.util.ArrayList();
  var links = doc.select('li a');
  for (var i = 0; i < links.size(); i++) {
    out.add(links.get(i).parentNode());
  }
  return out;
})()
''', null);
      expect(result, isA<List>());
      final list = result as List;
      expect(list.length, 2);
      expect(list.every((item) => item is dom.Element), isTrue);
      rule.setContent(list.first);
      expect(rule.getString('a@text'), '甲');
      expect(rule.getString('a@href'), '/a');
    });
  });

  group('Packages.java 加密与字节工具', () {
    late LegadoQuickJsRuntime runtime;

    setUp(() {
      runtime = LegadoQuickJsRuntime(host: LegadoJsHost());
    });

    tearDown(() {
      runtime.dispose();
    });

    test('Cipher 支持 AES CBC/ECB/CTR/GCM 与 DES/ECB', () {
      final result = runtime.evaluate(r'''
(function () {
  var Cipher = Packages.javax.crypto.Cipher;
  var SecretKeySpec = Packages.javax.crypto.spec.SecretKeySpec;
  var IvParameterSpec = Packages.javax.crypto.spec.IvParameterSpec;
  var GCMParameterSpec = Packages.javax.crypto.spec.GCMParameterSpec;
  function toHex(bytes) {
    var out = '';
    for (var i = 0; i < bytes.length; i++) {
      var h = (bytes[i] & 255).toString(16);
      out += h.length < 2 ? '0' + h : h;
    }
    return out;
  }
  var zeros16 = new Array(16);
  for (var i = 0; i < 16; i++) zeros16[i] = 0;
  var aesEcb = Cipher.getInstance('AES/ECB/NoPadding');
  aesEcb.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(zeros16, 'AES'));
  var ecbEnc = aesEcb.doFinal(zeros16);
  aesEcb.init(Cipher.DECRYPT_MODE, new SecretKeySpec(zeros16, 'AES'));
  var ecbDec = aesEcb.doFinal(ecbEnc);

  var key = new Packages.java.lang.String('0123456789abcdef').getBytes('UTF-8');
  var iv = new Packages.java.lang.String('fedcba9876543210').getBytes('UTF-8');
  var plain = new Packages.java.lang.String('legado-中文').getBytes('UTF-8');
  var cbc = Cipher.getInstance('AES/CBC/PKCS5Padding');
  cbc.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(key, 'AES'),
    new IvParameterSpec(iv));
  var cbcEnc = cbc.doFinal(plain);
  cbc.init(Cipher.DECRYPT_MODE, new SecretKeySpec(key, 'AES'),
    new IvParameterSpec(iv));
  var cbcText = new Packages.java.lang.String(cbc.doFinal(cbcEnc), 'UTF-8');

  var ctr = Cipher.getInstance('AES/CTR/NoPadding');
  ctr.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(key, 'AES'),
    new IvParameterSpec(iv));
  var ctrEnc = ctr.doFinal(plain);
  ctr.init(Cipher.DECRYPT_MODE, new SecretKeySpec(key, 'AES'),
    new IvParameterSpec(iv));
  var ctrText = new Packages.java.lang.String(ctr.doFinal(ctrEnc), 'UTF-8');

  var gcmIv = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];
  var gcm = Cipher.getInstance('AES/GCM/NoPadding');
  gcm.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(key, 'AES'),
    new GCMParameterSpec(128, gcmIv));
  var gcmEnc = gcm.doFinal(plain);
  gcm.init(Cipher.DECRYPT_MODE, new SecretKeySpec(key, 'AES'),
    new GCMParameterSpec(128, gcmIv));
  var gcmText = new Packages.java.lang.String(gcm.doFinal(gcmEnc), 'UTF-8');

  var desZeros = [0, 0, 0, 0, 0, 0, 0, 0];
  var des = Cipher.getInstance('DES/ECB/NoPadding');
  des.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(desZeros, 'DES'));
  var desEnc = des.doFinal(desZeros);

  return JSON.stringify({
    ecbHex: toHex(ecbEnc),
    ecbDecHex: toHex(ecbDec),
    cbcText: cbcText.toString(),
    cbcDiff: toHex(cbcEnc) !== toHex(plain),
    ctrText: ctrText.toString(),
    gcmLen: gcmEnc.length,
    gcmText: gcmText.toString(),
    desHex: toHex(desEnc)
  });
})()
''', {});
      final data = jsonDecode(result as String) as Map;
      expect(data['ecbHex'], '66e94bd4ef8a2c3b884cfa59ca342b2e');
      expect(data['ecbDecHex'], '00000000000000000000000000000000');
      expect(data['cbcText'], 'legado-中文');
      expect(data['cbcDiff'], isTrue);
      expect(data['ctrText'], 'legado-中文');
      expect(data['gcmLen'], greaterThan(10));
      expect(data['gcmText'], 'legado-中文');
      expect((data['desHex'] as String).toUpperCase(), '8CA64DE9C1B123A7');
    });

    test('MessageDigest、Mac、SecureRandom 与 BigInteger', () {
      final result = runtime.evaluate(r'''
(function () {
  function toHex(bytes) {
    var out = '';
    for (var i = 0; i < bytes.length; i++) {
      var h = (bytes[i] & 255).toString(16);
      out += h.length < 2 ? '0' + h : h;
    }
    return out;
  }
  var MD = Packages.java.security.MessageDigest;
  var sha = MD.getInstance('SHA-256');
  var shaHex = toHex(sha.digest(
    new Packages.java.lang.String('abc').getBytes('UTF-8')));
  var md5 = MD.getInstance('MD5');
  md5.update(new Packages.java.lang.String('a'));
  md5.update(new Packages.java.lang.String('bc'));
  var md5Hex = toHex(md5.digest());

  var Mac = Packages.javax.crypto.Mac;
  var mac = Mac.getInstance('HmacSHA256');
  mac.init(new Packages.javax.crypto.spec.SecretKeySpec(
    new Packages.java.lang.String('key').getBytes('UTF-8'), 'HmacSHA256'));
  var macHex = toHex(mac.doFinal(new Packages.java.lang.String(
    'The quick brown fox jumps over the lazy dog').getBytes('UTF-8')));

  var random = new Packages.java.security.SecureRandom();
  var buffer = new Array(16);
  random.nextBytes(buffer);
  var nonzero = 0;
  for (var i = 0; i < buffer.length; i++) {
    if (buffer[i] !== 0) nonzero++;
  }
  var seedLen = random.generateSeed(8).length;
  var bounded = random.nextInt(10);

  var BI = Packages.java.math.BigInteger;
  var p = new BI('61');
  var q = new BI('53');
  var n = p.multiply(q);
  var e = BI.valueOf(17);
  var m = new BI('65');
  var c = m.modPow(e, n);
  var d = new BI('2753');
  var back = c.modPow(d, n);
  var negative = new BI('-ff', 16);
  var roundTrip = new BI(negative.toByteArray());
  return JSON.stringify({
    sha: shaHex,
    md5: md5Hex,
    mac: macHex,
    nonzero: nonzero,
    seedLen: seedLen,
    boundedOk: bounded >= 0 && bounded < 10,
    modPow: c.toString(),
    back: back.toString(),
    n: n.toString(),
    neg: negative.toString(),
    negBack: roundTrip.toString(),
    hex: new BI('2790').toString(16),
    bits: new BI('255').bitLength(),
    and: new BI('12').and(new BI('10')).toString()
  });
})()
''', {});
      final data = jsonDecode(result as String) as Map;
      expect(
        data['sha'],
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      expect(data['md5'], '900150983cd24fb0d6963f7d28e17f72');
      expect(
        data['mac'],
        'f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8',
      );
      expect(data['nonzero'], greaterThan(0));
      expect(data['seedLen'], 8);
      expect(data['boundedOk'], isTrue);
      expect(data['modPow'], '2790');
      expect(data['back'], '65');
      expect(data['n'], '3233');
      expect(data['neg'], '-255');
      expect(data['negBack'], '-255');
      expect(data['hex'], 'ae6');
      expect(data['bits'], 8);
      expect(data['and'], '8');
    });

    test('字节流、GZIP 与 Inflater 解压', () {
      final result = runtime.evaluate(r'''
(function () {
  var IO = Packages.java.io;
  var Z = Packages.java.util.zip;
  var text = '第一行\n第二行\n第三行';
  var bytes = new Packages.java.lang.String(text).getBytes('UTF-8');

  var bos = new IO.ByteArrayOutputStream();
  bos.write(bytes, 0, bytes.length);
  var copiedText = bos.toString('UTF-8');
  var roundTrip = new IO.ByteArrayInputStream(bos.toByteArray());
  var buffer = new Array(bos.size());
  var readCount = roundTrip.read(buffer, 0, buffer.length);
  var bsText = new Packages.java.lang.String(buffer, 'UTF-8').toString();

  var gzipBuffer = new IO.ByteArrayOutputStream();
  var gzipOut = new Z.GZIPOutputStream(gzipBuffer);
  gzipOut.write(bytes);
  gzipOut.close();
  var gzipBytes = gzipBuffer.toByteArray();

  var reader = new IO.BufferedReader(new IO.InputStreamReader(
    new Z.GZIPInputStream(new IO.ByteArrayInputStream(gzipBytes)), 'UTF-8'));
  var lines = [];
  var line;
  while ((line = reader.readLine()) !== null) lines.push(line);
  reader.close();

  var inflater = new Z.Inflater();
  inflater.setInput(gzipBytes);
  var out = new IO.ByteArrayOutputStream();
  var chunk = new Array(4);
  while (!inflater.finished()) {
    var n = inflater.inflate(chunk, 0, chunk.length);
    if (n <= 0) break;
    out.write(chunk, 0, n);
  }
  inflater.end();
  var inflatedText = out.toString('UTF-8');

  var inflaterStream = new Z.InflaterInputStream(
    new IO.ByteArrayInputStream(gzipBytes));
  var streamBytes = [];
  var b;
  while ((b = inflaterStream.read()) !== -1) streamBytes.push(b);
  var streamText = new Packages.java.lang.String(streamBytes, 'UTF-8').toString();

  return JSON.stringify({
    copiedText: copiedText,
    readCount: readCount,
    bsText: bsText,
    gzipLen: gzipBytes.length,
    lines: lines,
    inflatedText: inflatedText,
    streamText: streamText
  });
})()
''', {});
      final data = jsonDecode(result as String) as Map;
      expect(data['copiedText'], '第一行\n第二行\n第三行');
      expect(data['readCount'], greaterThan(0));
      expect(data['bsText'], '第一行\n第二行\n第三行');
      expect(data['gzipLen'], greaterThan(10));
      expect(data['lines'], ['第一行', '第二行', '第三行']);
      expect(data['inflatedText'], '第一行\n第二行\n第三行');
      expect(data['streamText'], '第一行\n第二行\n第三行');
    });

    test('String、StringBuilder、Arrays、Base64、URLEncoder 与 System', () {
      final result = runtime.evaluate(r'''
(function () {
  var bytes = new Packages.java.lang.String('中文abc').getBytes('UTF-8');
  var decoded = new Packages.java.lang.String(bytes, 'UTF-8');
  var viaGlobal = new java.lang.String('global-ok');
  var sb = new Packages.java.lang.StringBuilder();
  sb.append('a').append(1).append(null).append(decoded.substring(0, 2));
  var arr = [1, 2, 3, 4];
  var copied = Packages.java.util.Arrays.copyOfRange(arr, 1, 4);
  var extended = Packages.java.util.Arrays.copyOf(arr, 6);
  var dest = [0, 0, 0, 0];
  Packages.java.lang.System.arraycopy(arr, 0, dest, 1, 2);
  var reflected = Packages.java.lang.reflect.Array.newInstance(
    Packages.java.lang.Byte.TYPE, 3);
  reflected[0] = 9;

  var java64 = Packages.java.util.Base64.getEncoder()
    .encodeToString(bytes);
  var javaDecoded = new Packages.java.lang.String(
    Packages.java.util.Base64.getDecoder().decode(java64), 'UTF-8').toString();
  var android64 = Packages.android.util.Base64.encodeToString(
    bytes, Packages.android.util.Base64.NO_WRAP);
  var androidDecoded = new Packages.java.lang.String(
    Packages.android.util.Base64.decode(android64, 0), 'UTF-8').toString();

  var charsetName = Packages.java.nio.charset.Charset.forName('GBK').name();
  var encodedUrl = Packages.java.net.URLEncoder.encode('a b中文', 'UTF-8');
  var decodedUrl = Packages.java.net.URLDecoder.decode(encodedUrl, 'UTF-8');
  var tempProp = Packages.java.lang.System.setProperty('demo.key', 'demo');
  var tempVal = Packages.java.lang.System.getProperty('demo.key');
  var sep = Packages.java.lang.System.getProperty('line.separator');
  return JSON.stringify({
    decoded: decoded.toString(),
    viaGlobal: viaGlobal.toString(),
    sb: sb.toString(),
    copied: copied,
    extended: extended,
    dest: dest,
    reflected: reflected,
    java64: java64,
    javaDecoded: javaDecoded,
    androidDecoded: androidDecoded,
    charsetName: charsetName,
    encodedUrl: encodedUrl,
    decodedUrl: decodedUrl,
    tempProp: tempProp,
    tempVal: tempVal,
    sepCode: sep.charCodeAt(0)
  });
})()
''', {});
      final data = jsonDecode(result as String) as Map;
      expect(data['decoded'], '中文abc');
      expect(data['viaGlobal'], 'global-ok');
      expect(data['sb'], 'a1null中文');
      expect(data['copied'], [2, 3, 4]);
      expect(data['extended'], [1, 2, 3, 4, 0, 0]);
      expect(data['dest'], [0, 1, 2, 0]);
      expect(data['reflected'], [9, 0, 0]);
      expect(data['java64'], base64.encode(utf8.encode('中文abc')));
      expect(data['javaDecoded'], '中文abc');
      expect(data['androidDecoded'], '中文abc');
      expect(data['charsetName'], 'GBK');
      expect(data['encodedUrl'], 'a+b%E4%B8%AD%E6%96%87');
      expect(data['decodedUrl'], 'a b中文');
      expect(data['tempProp'], isNull);
      expect(data['tempVal'], 'demo');
      expect(data['sepCode'], 10);
    });

    test('Inflater 支持纯 deflate 与 zlib，JavaString 可直接作为规则返回值', () {
      final result = runtime.evaluate(r'''
(function () {
  var rawHex = '011e00e1ffe69cace69687e794b1e58583e5a495e58e8be7bca9e6b58be8af95e38082';
  var zlibHex = '789c011e00e1ffe69cace69687e794b1e58583e5a495e58e8be7bca9e6b58be8af95e38082484d14ea';
  var IO = Packages.java.io;
  var Z = Packages.java.util.zip;
  var raw = java.hexDecodeToByteArray(rawHex);
  var inf = new Z.Inflater(true);
  inf.setInput(raw);
  var out = new IO.ByteArrayOutputStream();
  var buf = Packages.java.lang.reflect.Array.newInstance(
    Packages.java.lang.Byte.TYPE, 8);
  while (!inf.finished()) {
    var n = inf.inflate(buf, 0, buf.length);
    if (n <= 0) break;
    out.write(buf, 0, n);
  }
  inf.end();
  var rawText = out.toString('UTF-8');

  var zlibBytes = java.hexDecodeToByteArray(zlibHex);
  var inf2 = new Z.Inflater();
  inf2.setInput(zlibBytes, 0, zlibBytes.length);
  var target = Packages.java.util.Arrays.copyOf(zlibBytes, 30);
  inf2.inflate(target);
  inf2.end();
  var zlibText = new Packages.java.lang.String(target, 'UTF-8').toString();

  var lat1Bytes = new Packages.java.lang.String('café').getBytes(
    Packages.java.nio.charset.Charset.forName('ISO-8859-1'));
  var lat1Text = new Packages.java.lang.String(lat1Bytes, 'ISO-8859-1').toString();
  var sliceText = new Packages.java.lang.String(
    new Packages.java.lang.String('中文abc').getBytes('UTF-8'), 0, 6, 'UTF-8').toString();
  return JSON.stringify({
    rawText: rawText,
    zlibText: zlibText,
    lat1Text: lat1Text,
    sliceText: sliceText
  });
})()
''', {});
      final data = jsonDecode(result as String) as Map;
      expect(data['rawText'], '本文由元夕压缩测试。');
      expect(data['zlibText'], '本文由元夕压缩测试。');
      expect(data['lat1Text'], 'café');
      expect(data['sliceText'], '中文');

      final rule = AnalyzeRule(content: '', jsRuntime: runtime);
      final direct = rule.evalJS(r'''
(function () {
  var bytes = new Packages.java.lang.String('直接返回').getBytes('UTF-8');
  return new java.lang.String(bytes, 0, bytes.length, 'UTF-8');
})()
''', null);
      expect(direct, '直接返回');
    });
  });

  group('Legado 宿主扩展 API', () {
    test('StrResponse、响应头访问器与 okio.Buffer', () {
      final runtime = LegadoQuickJsRuntime(host: LegadoJsHost());
      addTearDown(runtime.dispose);
      final result = runtime.evaluate(r'''
(function () {
  var resp = new Packages.io.legado.app.help.http.StrResponse(
    'https://example.com/a', '正文',
    {'Set-Cookie': ['a=1', 'b=2']}, 201);
  var resp2 = Packages.io.legado.app.help.http.StrResponse(
    'https://example.com/b', 'B');
  var buf = new Packages.okio.Buffer();
  buf.writeUtf8('hello');
  return [
    resp.url(), resp.body(), resp.code(), resp.isSuccessful(),
    resp.headers().get('set-cookie'), resp.headers().get('SET-COOKIE'),
    resp.header('set-cookie'), resp.request().url(),
    String(resp.raw().priorResponse()), String(resp),
    resp2.body(), resp2.code(), buf.readUtf8()
  ].join('|');
})()
''', {});
      expect(
        result,
        'https://example.com/a|正文|201|true|a=1|a=1|a=1|'
        'https://example.com/a|null|正文|B|200|hello',
      );
    });

    test('java.getHeaderMap/putHeader、应用变体与 UI 动作回调', () {
      final actions = <List<Object?>>[];
      final host = LegadoJsHost();
      host.uiHandler = (action, params) {
        actions.add([action, params]);
      };
      final runtime = LegadoQuickJsRuntime(host: host);
      addTearDown(runtime.dispose);
      final source = <String, Object?>{
        'bookSourceUrl': 'https://example.com',
        'enabledCookieJar': false,
        'header': '{"X-A":"1"}',
        'loginHeader': '{"X-B":"2"}',
      };
      final result = runtime.evaluate(r'''
(function () {
  var hm = java.getHeaderMap();
  var before = hm.get('X-A') + ',' + hm.get('X-B');
  hm.put('Authorization', 'Bearer t');
  var after = java.getHeaderMap().get('Authorization');
  var qread = 'no';
  try { java.qread(); qread = 'yes'; } catch (e) { qread = 'threw'; }
  var sb = java.searchBook('关键词');
  java.startBrowser('https://example.com/b', '标题');
  java.open('route', 'https://example.com', '标题');
  java.copyText('text');
  return [java.getAppVariant(), before, after, qread, sb].join('|');
})()
''', {'source': source});
      expect(result, 'legado|1,2|Bearer t|threw|true');
      final loginHeader =
          jsonDecode(source['loginHeader'] as String) as Map<String, dynamic>;
      expect(loginHeader['X-B'], '2');
      expect(loginHeader['Authorization'], 'Bearer t');
      expect(
        actions.map((item) => item.first).toList(),
        containsAll(['searchBook', 'startBrowser', 'open', 'copyText']),
      );
      final search = actions.firstWhere((item) => item.first == 'searchBook');
      expect((search[1] as Map)['keyword'], '关键词');
      final start = actions.firstWhere((item) => item.first == 'startBrowser');
      expect((start[1] as Map)['url'], 'https://example.com/b');
    });

    test('java.getCookieStore 读写与删除 Cookie', () {
      final store = LegadoCookieStore();
      final runtime = LegadoQuickJsRuntime(
        host: LegadoJsHost(cookieStore: store),
      );
      addTearDown(runtime.dispose);
      final result = runtime.evaluate(r'''
(function () {
  cookie.setCookie('https://example.com/', 'sid=abc; theme=dark');
  var st = java.getCookieStore();
  var value = st.getCookie('https://example.com/path');
  var cookies = st.getCookies('https://example.com/');
  st.setCookie('https://example.com/', 'uid=1');
  var updated = st.getCookie('https://example.com/');
  st.removeCookie('https://example.com/');
  var cleared = st.getCookie('https://example.com/');
  return [value, cookies.length, cookies[0].getName(),
    cookies[0].getValue(), updated.indexOf('uid=1') >= 0, cleared].join('|');
})()
''', {});
      expect(result, 'sid=abc; theme=dark|2|sid|abc|true|');
    });

    test('java.createAsymmetricCrypto RSA PKCS1 加解密', () {
      final runtime = LegadoQuickJsRuntime(host: LegadoJsHost());
      addTearDown(runtime.dispose);
      final result = runtime.evaluate(r'''
(function () {
  var PRIV = 'MIICeAIBADANBgkqhkiG9w0BAQEFAASCAmIwggJeAgEAAoGBALMHnZapg0b+aW4aA5QFuI6+TYSoM8yoxxBo5E1CabnJkieQpTsCJi2KGhGcugGDL7ifaKTFDDW7Uy6Eb+QhI74UC+CYHDsAKw3fyoumrIm6vm78fOocdd5TAGsqt5a7BnALuiIRtK7jaTK6H9xP+xZaeZ5QGocSG4fdUeB4mKXvAgMBAAECgYEAn0uya6Eu3td2ZfIdpvKkMdagUN39ISg336EFKr1iJ150fmHUszmJUNHlujASzU+2AXdNe/ack563N9e9W2YlTvlvH2XPVwvMotmvvEQ5HtabBYxMonZVHB2ifx+adxL3ajFWS/wfZ7J3n+nTo5A9Jg4Dq3HxWj4AlVDkOm4rngkCQQDet1k+WJXl17i4AsiCJJVgNu1uhceR6iCIp63KQ9tyYXzvjU4dkrftNugEEX7HhnCMKjHoMiSfNOPlUz5KaWjDAkEAzcjqWiSXmSgt8iuTaef5e4NE2eiwKoBH/w9vVV+OW6NeVuG8/LfO9awwq+Y+FTd85fGBBgSlsMIb6/oAI9dbZQJBAM3yCYpHbEVfl6ZAnJ0Lqz2PTTsYZhUdxPvY4jHZUcGROHBj4EokdAPc8+tfKjbisIxMMF4gkBDQXbSfp0gz9PUCQGrUEIT3VhPWPfPoF0D1ghhSjx2opDuMGNQaSSvCzX5ZExJ7Yca4DSKQXzv97ODKy3X7p4VeSD24pxIb2JLCq9kCQQDO+C8PZmFOaEkq4jdw7UAGP7HqZW+2k1XczF1dO2CBMDoUp+87U97kLapDPk0Ec4LNYD6Jje5bzYIWzXiv+IEd';
  var PUB = 'MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQCzB52WqYNG/mluGgOUBbiOvk2EqDPMqMcQaORNQmm5yZInkKU7AiYtihoRnLoBgy+4n2ikxQw1u1MuhG/kISO+FAvgmBw7ACsN38qLpqyJur5u/HzqHHXeUwBrKreWuwZwC7oiEbSu42kyuh/cT/sWWnmeUBqHEhuH3VHgeJil7wIDAQAB';
  var CT = 'hyQ05tXXhmbBlGUPQWcowOAcuDedESb5qsBlU92Td/8HUYH2yYpdHtamp0zeP++voFtGVZMzyQqe72vjcD3jcHzXzpsIS0/c86muVZRJBIwRq7HGZbMlqP8DH7WC4gv6MX3jN/PSORIRW4X08+R78XVMna0nWrqYaDtvTThXfqU=';
  var rsa = java.createAsymmetricCrypto('RSA/ECB/PKCS1Padding');
  rsa.setPrivateKey(java.base64DecodeToByteArray(PRIV));
  var dec = rsa.decryptStr(CT, false);
  var pub = java.createAsymmetricCrypto('RSA/ECB/PKCS1Padding');
  pub.setPublicKey(java.base64DecodeToByteArray(PUB));
  var b64 = pub.encryptBase64('元夕RSA');
  var rt = rsa.decryptStr(b64, false);
  var hx = pub.encryptHex('hex-data');
  var rt2 = rsa.decryptStr(hx, true);
  return [dec, rt, rt2].join('|');
})()
''', {});
      expect(result, 'hello-rsa|元夕RSA|hex-data');
    });

    test('book.readConfig 初始化与 setUseReplaceRule 同步', () {
      final runtime = LegadoQuickJsRuntime(host: LegadoJsHost());
      addTearDown(runtime.dispose);
      final book = <String, Object?>{
        'name': '测试书',
        'variable': '',
      };
      final result = runtime.evaluate(r'''
(function () {
  var missing = book.readConfig == null ||
    book.readConfig.useReplaceRule == null;
  book.setUseReplaceRule(false);
  book.setReverseToc(true);
  return [missing, book.readConfig.useReplaceRule,
    book.readConfig.reverseToc].join('|');
})()
''', {'book': book});
      expect(result, 'true|false|true');
      final config = book['readConfig'] as Map;
      expect(config['useReplaceRule'], isFalse);
      expect(config['reverseToc'], isTrue);
    });

    test('ByteBuffer、Hutool、JsonPath、LockSupport 与 AnalyzeRule', () {
      final runtime = LegadoQuickJsRuntime(host: LegadoJsHost());
      addTearDown(runtime.dispose);
      final rule = AnalyzeRule(
        content: '<div><a href="/x">甲</a></div>',
        jsRuntime: runtime,
      );
      final result = rule.evalJS(r'''
(function () {
  var bb = Packages.java.nio.ByteBuffer.allocate(4);
  bb.putInt(305419896);
  var arr = bb.array();
  var bufHex = '';
  for (var i = 0; i < arr.length; i++) {
    bufHex += (arr[i] < 16 ? '0' : '') + (arr[i] & 255).toString(16);
  }
  var hexUtil = Packages.cn.hutool.core.util.HexUtil;
  var digest = Packages.cn.hutool.crypto.digest.DigestUtil;
  var encoded = String(hexUtil.encodeHexStr('元夕'));
  var decoded = String(hexUtil.decodeHexStr(encoded));
  Packages.java.util.concurrent.locks.LockSupport.parkNanos(this, 1000);
  var jp = Packages.com.jayway.jsonpath.JsonPath.read(
    '{"list":[{"title":"a"},{"title":"b"}]}',
    '$.list[0:2].title'
  );
  var bare = com.jayway.jsonpath.JsonPath.read('{"a":1}', '$.a');
  var analyze = new Packages.io.legado.app.model.analyzeRule.AnalyzeRule();
  var got = String(analyze.setContent('<p class="t">标题</p>')
    .getString('class.t@text'));
  var got2 = String(new Packages.io.legado.app.model.analyzeRule.AnalyzeRule()
    .getString('class.t@text', '<p class="t">另一个</p>'));
  var el = new Packages.io.legado.app.model.analyzeRule.AnalyzeRule()
    .setContent('<div><b>元素</b></div>').getElement('tag.b');
  var elText = el && typeof el.text === 'function' ? el.text() : String(el);
  return [
    bufHex,
    encoded,
    decoded,
    String(digest.md5Hex('abc')),
    jp.join(','),
    String(bare),
    got,
    got2,
    String(elText)
  ].join('|');
})()
''', null);
      expect(
        result,
        '12345678|e58583e5a495|元夕|900150983cd24fb0d6963f7d28e17f72|'
        'a,b|1|标题|另一个|元素',
      );
    });

    test('脚本死循环触发原生超时中断并可恢复复用', () {
      final runtime = LegadoQuickJsRuntime(
        host: LegadoJsHost(),
        evaluationTimeout: const Duration(milliseconds: 80),
      );
      addTearDown(runtime.dispose);

      expect(
        () => runtime.evaluate('while (true) {}', {}),
        throwsA(isA<LegadoJsTimeoutException>()),
      );
      expect(runtime.evaluate('1 + 2', {}), 3);

      expect(
        () => runtime.evaluate('for (;;) {}', {}),
        throwsA(isA<LegadoJsTimeoutException>()),
      );
      expect(
        () => runtime.evaluate(r'''
(function () {
  var i = 0;
  while (true) { i++; }
  return i;
})()
''', {}),
        throwsA(isA<LegadoJsTimeoutException>()),
      );
      expect(
        () => runtime.evaluate(r'''
try {
  while (true) {}
} catch (e) {
  'caught';
}
''', {}),
        throwsA(isA<LegadoJsTimeoutException>()),
      );
      expect(
        runtime.evaluate(
          'var s = 0; for (var i = 0; i < 1000; i++) s += i; s',
          {},
        ),
        499500,
      );
    });
  });
}
