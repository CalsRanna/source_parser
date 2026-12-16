import 'dart:convert';
import 'dart:io';

import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:source_parser/legado/net/analyze_url.dart';
import 'package:source_parser/legado/net/charset_detector.dart';
import 'package:source_parser/legado/net/cookie_store.dart';

void main() {
  group('AnalyzeUrl', () {
    test('相对地址基于 baseUrl 补全', () {
      final url = AnalyzeUrl(
        '/search?q=1',
        baseUrl: 'https://example.com',
      );
      expect(url.requestUrl, 'https://example.com/search?q=1');
      expect(url.urlNoQuery, 'https://example.com/search');
      expect(url.baseUrl, 'https://example.com');
    });

    test('替换 {{key}}、{{page}} 与表达式', () {
      final url = AnalyzeUrl(
        '/search?q={{key}}&page={{page}}&offset={{(page-1)*20}}',
        key: '遮天',
        page: 2,
        baseUrl: 'https://example.com',
      );
      expect(
        url.requestUrl,
        'https://example.com/search?q=%E9%81%AE%E5%A4%A9&page=2&offset=20',
      );
    });

    test('页码模板 <a,b,c> 按页选择', () {
      expect(
        AnalyzeUrl(
          'https://example.com/list/<1,2,3>.html',
          page: 1,
        ).requestUrl,
        'https://example.com/list/1.html',
      );
      expect(
        AnalyzeUrl(
          'https://example.com/list/<1,2,3>.html',
          page: 2,
        ).requestUrl,
        'https://example.com/list/2.html',
      );
      expect(
        AnalyzeUrl(
          'https://example.com/list/<1,2,3>.html',
          page: 5,
        ).requestUrl,
        'https://example.com/list/3.html',
      );
    });

    test('URL 中 @js: 与 @result 变量', () {
      final url = AnalyzeUrl(
        'https://example.com/a?x=1@js:result + "&y=2"',
      );
      expect(url.requestUrl, 'https://example.com/a?x=1&y=2');
    });

    test('合并书源 header 与 URL 选项 headers，后者覆盖同名项', () {
      final url = AnalyzeUrl(
        '/x,${jsonEncode({
              'headers': {'User-Agent': 'OptionUA', 'X-Test': '1'}
            })}',
        baseUrl: 'https://example.com',
        header: jsonEncode({
          'User-Agent': 'SourceUA',
          'Referer': 'https://ref.example',
        }),
      );
      expect(url.headerMap['User-Agent'], 'OptionUA');
      expect(url.headerMap['Referer'], 'https://ref.example');
      expect(url.headerMap['X-Test'], '1');
      expect(
        url.headerMap.keys.where((k) => k.toLowerCase() == 'user-agent').length,
        1,
      );
    });

    test('书源未配置 UA 时使用默认 UA', () {
      final url = AnalyzeUrl('https://example.com', header: '{}');
      expect(url.headerMap['User-Agent'], contains('Mozilla/5.0'));
    });

    test('解析 JSON 请求选项的全部常用字段', () {
      final option = jsonEncode({
        'method': 'POST',
        'charset': 'gbk',
        'headers': {'Content-Type': 'application/json'},
        'body': {'a': '{{page}}'},
        'retry': '2',
        'timeout': '5000',
        'followRedirects': false,
        'webView': false,
        'type': null,
        'bodyJs': 'result',
        'webJs': 'js-code',
      });
      final url = AnalyzeUrl(
        '/api,$option',
        baseUrl: 'https://example.com',
        page: 1,
      );
      expect(url.httpMethod, LegadoRequestMethod.post);
      expect(url.charset, 'gbk');
      expect(url.option?.retry, 2);
      expect(url.retry, 2);
      expect(url.timeout, const Duration(seconds: 5));
      expect(url.followRedirects, isFalse);
      expect(url.useWebView, isFalse);
      expect(url.body, '{"a":"1"}');
      expect(url.encodedForm, isNull);
      expect(url.bodyJs, 'result');
      expect(url.webJs, 'js-code');
      expect(url.headerMap['Content-Type'], 'application/json');
    });

    test('选项 js 字段可改写 URL', () {
      final option = jsonEncode({'js': "result.replace('/old', '/new')"});
      final url = AnalyzeUrl(
        'https://example.com/old,$option',
      );
      expect(url.requestUrl, 'https://example.com/new');
    });

    test('损坏的选项 JSON 不影响 URL 本身', () {
      final url = AnalyzeUrl(
        'https://example.com/x,{broken',
        baseUrl: 'https://example.com',
      );
      expect(url.option, isNull);
      expect(url.urlNoQuery, 'https://example.com/x');
    });

    test('查询串：已编码的保持原样', () {
      final url = AnalyzeUrl(
        'https://example.com/s?q=%E4%B8%AD%E6%96%87&p=1',
      );
      expect(
        url.requestUrl,
        'https://example.com/s?q=%E4%B8%AD%E6%96%87&p=1',
      );
    });

    test('查询串：未编码中文按 UTF-8 编码', () {
      final url = AnalyzeUrl('https://example.com/s?q=中文');
      expect(
        url.requestUrl,
        'https://example.com/s?q=%E4%B8%AD%E6%96%87',
      );
    });

    test('查询串：charset=gbk 按 GBK 编码', () {
      final option = jsonEncode({'charset': 'gbk'});
      final url = AnalyzeUrl(
        'https://example.com/s?q=中文,$option',
      );
      final expected = _hexBytes(gbk.encode('中文'));
      expect(url.requestUrl, 'https://example.com/s?q=$expected');
      expect(url.requestUrl, 'https://example.com/s?q=%D6%D0%CE%C4');
    });

    test('查询串：charset=escape 使用 %uXXXX 转义', () {
      final option = jsonEncode({'charset': 'escape'});
      final url = AnalyzeUrl(
        'https://example.com/s?q=中 文,$option',
      );
      expect(
        url.requestUrl,
        'https://example.com/s?q=%u4e2d%20%u6587',
      );
    });

    test('POST 表单：UTF-8 编码，空格转 +', () {
      final option = jsonEncode({
        'method': 'POST',
        'body': 'q=中 文&p={{page}}',
        'charset': 'utf-8',
      });
      final url = AnalyzeUrl(
        'https://example.com/post,$option',
        page: 2,
      );
      expect(url.httpMethod, LegadoRequestMethod.post);
      expect(url.encodedForm, 'q=%E4%B8%AD+%E6%96%87&p=2');
      expect(url.requestUrl, 'https://example.com/post');
    });

    test('POST 表单：GBK 编码', () {
      final option = jsonEncode({
        'method': 'POST',
        'body': 'q=中文',
        'charset': 'gbk',
      });
      final url = AnalyzeUrl('https://example.com/post,$option');
      expect(url.encodedForm, 'q=%D6%D0%CE%C4');
    });

    test('POST 表单：未指定 charset 时已编码值保持原样', () {
      final option = jsonEncode({
        'method': 'POST',
        'body': 'q=%E4%B8%AD&p=1',
      });
      final url = AnalyzeUrl('https://example.com/post,$option');
      expect(url.encodedForm, 'q=%E4%B8%AD&p=1');
    });

    test('POST 表单：未指定 charset 时中文按 UTF-8 编码', () {
      final option = jsonEncode({
        'method': 'POST',
        'body': 'q=中文',
      });
      final url = AnalyzeUrl('https://example.com/post,$option');
      expect(url.encodedForm, 'q=%E4%B8%AD%E6%96%87');
    });

    test('POST JSON body 不作为表单编码', () {
      final option = jsonEncode({
        'method': 'POST',
        'body': '{"a":1}',
      });
      final url = AnalyzeUrl('https://example.com/post,$option');
      expect(url.body, '{"a":1}');
      expect(url.encodedForm, isNull);
    });

    test('POST 显式 Content-Type 时不按表单编码', () {
      final option = jsonEncode({
        'method': 'POST',
        'body': 'a=中文',
        'headers': {'Content-Type': 'text/plain'},
      });
      final url = AnalyzeUrl('https://example.com/post,$option');
      expect(url.body, 'a=中文');
      expect(url.encodedForm, isNull);
    });

    test('选项中的中文字符串 body 会被 {{}} 预替换', () {
      final option =
          '{"method":"POST","body":"title={{key}}","charset":"utf-8"}';
      final url = AnalyzeUrl(
        'https://example.com/post,$option',
        key: '遮天',
      );
      expect(url.encodedForm, 'title=%E9%81%AE%E5%A4%A9');
    });

    test('extraParams 覆盖 URL 中同名 JS 变量', () {
      final url = AnalyzeUrl(
        'https://example.com/s?page={{page}}',
        page: 1,
        extraParams: {'page': '3'},
      );
      expect(url.requestUrl, 'https://example.com/s?page=3');
    });
  });

  group('LegadoCookieStore', () {
    test('保存 Set-Cookie 并生成 Cookie 头', () {
      final store = LegadoCookieStore();
      store.saveFromHeaders('example.com', [
        'sid=abc; Path=/; HttpOnly',
        'theme=dark; Max-Age=3600',
      ]);
      final cookie = store.getCookie('example.com');
      expect(cookie, contains('sid=abc'));
      expect(cookie, contains('theme=dark'));
    });

    test('merge 时请求中显式 Cookie 覆盖同名存储项', () {
      final store = LegadoCookieStore();
      store.saveFromHeaders('example.com', ['sid=abc', 'a=1']);
      final merged = store.merge('example.com', 'sid=override; b=2');
      expect(merged, contains('sid=override'));
      expect(merged, isNot(contains('sid=abc')));
      expect(merged, contains('a=1'));
      expect(merged, contains('b=2'));
    });

    test('Max-Age=0 与过期 Expires 会删除 Cookie', () {
      final store = LegadoCookieStore();
      store.saveFromHeaders('example.com', ['sid=abc', 'old=1']);
      expect(store.getCookie('example.com'), contains('sid=abc'));
      store.saveFromHeaders('example.com', [
        'sid=deleted; Max-Age=0',
        'old=2; Expires=Thu, 01 Jan 1970 00:00:00 GMT',
      ]);
      expect(store.getCookie('example.com'), isEmpty);
    });

    test('按书源 key 隔离 Cookie', () {
      final store = LegadoCookieStore();
      store.saveFromHeaders('source-a', ['a=1']);
      store.saveFromHeaders('source-b', ['b=2']);
      expect(store.getCookie('source-a'), 'a=1');
      expect(store.getCookie('source-b'), 'b=2');
      store.clear('source-a');
      expect(store.getCookie('source-a'), isEmpty);
      expect(store.getCookie('source-b'), 'b=2');
    });

    test('支持写入与文件持久化', () async {
      final dir = await Directory.systemTemp.createTemp('legado_cookie_test_');
      final file = File('${dir.path}/cookies.json');
      {
        final store = LegadoCookieStore(storageFile: file);
        store.setCookie('example.com', 'token', 'xyz');
        store.saveFromHeaders('example.com', ['sid=abc']);
        expect(file.existsSync(), isTrue);
      }
      final reloaded = LegadoCookieStore(storageFile: file);
      expect(reloaded.getCookie('example.com'), contains('token=xyz'));
      expect(reloaded.getCookie('example.com'), contains('sid=abc'));
      await dir.delete(recursive: true);
    });
  });

  group('LegadoCharsetDetector', () {
    test('UTF-8 解码与 BOM 去除', () {
      final bytes = [0xEF, 0xBB, 0xBF, ...utf8.encode('中文abc')];
      expect(LegadoCharsetDetector.decode(bytes), '中文abc');
    });

    test('根据 meta charset 识别 GBK', () {
      final html = '<html><head><meta charset="gbk"></head>'
          '<body>中文内容</body></html>';
      final bytes = gbk.encode(html);
      final decoded = LegadoCharsetDetector.decode(
        bytes,
        contentType: 'text/html',
      );
      expect(decoded, contains('中文内容'));
    });

    test('根据 Content-Type 的 charset 识别 GBK', () {
      final bytes = gbk.encode('中文内容');
      expect(
        LegadoCharsetDetector.decode(
          bytes,
          contentType: 'text/html; charset=gbk',
        ),
        '中文内容',
      );
    });

    test('显式 charset 选项优先于内容 meta', () {
      final bytes = gbk.encode('<meta charset="utf-8">中文');
      expect(
        LegadoCharsetDetector.decode(bytes, explicitCharset: 'gbk'),
        '<meta charset="utf-8">中文',
      );
    });

    test('无任何声明且非合法 UTF-8 时回退 GBK', () {
      final bytes = gbk.encode('中文内容');
      expect(LegadoCharsetDetector.decode(bytes), '中文内容');
    });

    test('UTF-16LE BOM 解码', () {
      final bytes = <int>[0xFF, 0xFE, 0x2D, 0x4E, 0x87, 0x65];
      expect(LegadoCharsetDetector.decode(bytes), '中文');
    });

    test('识别 XML 声明的编码', () {
      final html = '<?xml version="1.0" encoding="gbk"?><r>中文</r>';
      final bytes = gbk.encode(html);
      expect(LegadoCharsetDetector.decode(bytes), contains('中文'));
    });

    test('charsetFromContentType 提取编码名', () {
      expect(
        LegadoCharsetDetector.charsetFromContentType(
          'text/html; charset="GBK"',
        ),
        'GBK',
      );
      expect(
        LegadoCharsetDetector.charsetFromContentType('application/json'),
        isNull,
      );
    });
  });
}

String _hexBytes(List<int> bytes) {
  return bytes
      .map((b) => '%${b.toRadixString(16).padLeft(2, '0').toUpperCase()}')
      .join();
}
