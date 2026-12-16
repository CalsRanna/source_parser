import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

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
        () => runtime.evaluate('java.webView(null, null, null)', {}),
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
}
