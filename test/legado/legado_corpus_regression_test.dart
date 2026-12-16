import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:source_parser/legado/flow/legado_flow_runner.dart';
import 'package:source_parser/legado/legado_source_engine.dart';
import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/legado/rule/analyze_rule.dart';
import 'package:source_parser/legado/source_codec.dart';
import 'package:source_parser/legado/webview/legado_web_view_runner.dart';
import 'package:source_parser/schema/source.dart' as schema;

import 'quickjs_test_helper.dart';

class _ReplayWebViewRunner implements LegadoWebViewRunner {
  final List<LegadoWebViewRequest> requests = [];
  LegadoWebViewResult Function(LegadoWebViewRequest request)? handler;

  @override
  Future<LegadoWebViewResult> load(LegadoWebViewRequest request) async {
    requests.add(request);
    final callback = handler;
    if (callback != null) return callback(request);
    if (request.isRule) {
      return LegadoWebViewResult(
        url: request.url,
        body: '由 WebView 脚本提取的正文。',
      );
    }
    return LegadoWebViewResult(
      url: request.url,
      body: request.html.isNotEmpty ? request.html : '<html></html>',
    );
  }
}

void main() {
  setUpAll(ensureQuickJsLibrary);

  late HttpServer server;
  late String baseUrl;
  final engine = LegadoSourceEngine.instance;
  late _ReplayWebViewRunner webViewRunner;
  late List<Map<String, Object?>> requests;

  const fileRoutes = {
    '/search.php': 'biquge_search.html',
    '/sort/xuanhuan': 'biquge_search.html',
    '/top': 'biquge_search.html',
    '/book/1001/': 'biquge_detail.html',
    '/toc/1001.html': 'biquge_toc_1.html',
    '/toc/1001_2.html': 'biquge_toc_2.html',
    '/chapter/1001/1.html': 'biquge_chapter_1.html',
    '/chapter/1001/1_2.html': 'biquge_chapter_1_2.html',
    '/xsearch': 'xpath_search.html',
    '/xbook/301.html': 'xpath_detail.html',
    '/xtoc/301.html': 'xpath_toc.html',
    '/xchapter/first.html': 'xpath_content.html',
    '/wsearch': 'webview_search.html',
    '/wbook/401.html': 'webview_detail.html',
    '/wtoc/401.html': 'webview_toc.html',
    '/wchapter/401/1.html': 'webview_chapter.html',
  };

  String responseText(String name) {
    return File('test/legado/corpus/responses/$name').readAsStringSync();
  }

  Future<void> writeFixture(
    HttpResponse response,
    String name, {
    bool json = false,
  }) async {
    response.headers.contentType =
        json ? ContentType.json : ContentType('text', 'html', charset: 'utf-8');
    response.write(responseText(name));
    await response.close();
  }

  setUp(() async {
    requests = [];
    webViewRunner = _ReplayWebViewRunner();
    engine.webViewRunner = webViewRunner;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://${server.address.address}:${server.port}';
    server.listen((request) async {
      final path = request.uri.path;
      final body = await utf8.decoder.bind(request).join();
      final requestHeaders = <String, String>{};
      request.headers.forEach((name, values) {
        requestHeaders[name.toLowerCase()] = values.join(', ');
      });
      requests.add({
        'path': path,
        'method': request.method,
        'query': Map<String, String>.from(request.uri.queryParameters),
        'headers': requestHeaders,
        'body': body,
      });
      final response = request.response;
      switch (path) {
        case '/api/search':
          await writeFixture(response, 'json_search.json', json: true);
          return;
        case '/api/list':
          await writeFixture(response, 'json_list.json', json: true);
          return;
        case '/book/201':
          await writeFixture(response, 'json_detail.json', json: true);
          return;
        case '/toc/201':
          await writeFixture(response, 'json_toc.json', json: true);
          return;
        case '/chapter/201/1':
          await writeFixture(response, 'json_content_1.json', json: true);
          return;
        case '/chapter/201/1_2':
          await writeFixture(response, 'json_content_2.json', json: true);
          return;
        case '/api/url':
          response.headers.contentType = ContentType.json;
          response.write(jsonEncode({
            'url': '/search.php?q=ajax&page=1',
          }));
          await response.close();
          return;
        case '/static/lib.js':
          response.headers.contentType = ContentType(
            'application',
            'javascript',
            charset: 'utf-8',
          );
          response.write(
            'function remoteTitle(t) { return "远程:" + String(t).trim(); }',
          );
          await response.close();
          return;
      }
      final file = fileRoutes[path];
      if (file != null) {
        await writeFixture(response, file);
        return;
      }
      response.statusCode = 404;
      await response.close();
    });
  });

  tearDown(() async {
    engine.webViewRunner = null;
    await server.close(force: true);
  });

  Map<String, dynamic> loadSourceMap(String name) {
    final text = File('test/legado/corpus/sources/$name')
        .readAsStringSync()
        .replaceAll('{{BASE_URL}}', baseUrl);
    return Map<String, dynamic>.from(jsonDecode(text) as Map);
  }

  LegadoBookSource loadSource(String name) {
    return LegadoBookSource.fromJson(loadSourceMap(name));
  }

  LegadoFlowRunner runnerFor(String name, {int sourceId = 0}) {
    return LegadoFlowRunner(
      engine: engine,
      source: loadSource(name),
      sourceId: sourceId,
    );
  }

  Map<String, Object?> lastRequest(String path) {
    return requests.lastWhere((item) => item['path'] == path);
  }

  Iterable<Map<String, Object?>> requestsTo(String path) {
    return requests.where((item) => item['path'] == path);
  }

  group('语料导入与导出', () {
    const files = [
      'biquge_html.json',
      'json_api.json',
      'xpath_js_lib.json',
      'webview_content.json',
    ];

    test('全部语料可识别、解析并往返导出', () {
      for (final name in files) {
        final raw = loadSourceMap(name);
        expect(SourceCodec.isLegadoSource(raw), isTrue, reason: name);
        final source = LegadoBookSource.fromJson(raw);
        expect(source.bookSourceName, isNotEmpty, reason: name);
        final entity = SourceCodec.fromLegado(source);
        expect(entity.isLegado, isTrue, reason: name);
        final exported = SourceCodec.toLegadoJson(entity);
        expect(exported['bookSourceName'], raw['bookSourceName'], reason: name);
        expect(exported['bookSourceUrl'], baseUrl, reason: name);
        for (final key in const [
          'searchUrl',
          'exploreUrl',
          'header',
          'jsLib',
          'loginUrl',
          'loginUi',
        ]) {
          if (raw.containsKey(key)) {
            expect(exported[key], raw[key], reason: '$name:$key');
          }
        }
        for (final ruleKey in const [
          'ruleSearch',
          'ruleExplore',
          'ruleBookInfo',
          'ruleToc',
          'ruleContent',
        ]) {
          if (raw[ruleKey] is Map) {
            final exportedRule = exported[ruleKey] as Map;
            for (final entry in (raw[ruleKey] as Map).entries) {
              expect(
                exportedRule[entry.key],
                entry.value,
                reason: '$name:$ruleKey.${entry.key}',
              );
            }
          }
        }
      }
    });
  });

  group('HTML 语料（笔趣阁风格）', () {
    test('搜索解析字段、格式化与分页参数', () async {
      final runner = runnerFor('biquge_html.json', sourceId: 11);
      final books = await runner.search('遮天', page: 2);
      final request = lastRequest('/search.php');
      expect(request['query'], {'q': '遮天', 'page': '2'});
      expect(
        ((request['headers'] as Map)['user-agent'] as String).toLowerCase(),
        contains('mozilla'),
      );
      expect(books, hasLength(2));
      final book = books.first;
      expect(book.name, '遮天');
      expect(book.author, '辰东');
      expect(book.category, '玄幻');
      expect(book.words, '120万字');
      expect(book.latestChapter, '最新章节：第一章 星空');
      expect(book.introduction, '冰冷与黑暗并存的宇宙深处。');
      expect(book.cover, '$baseUrl/cover/1001.jpg');
      expect(book.url, '$baseUrl/book/1001/');
      expect(book.updatedAt, '2024-06-01');
      expect(book.sourceId, 11);
      expect(books[1].name, '完美世界');
      expect(books[1].words, '5.6万字');
    });

    test('发现分类与页码替换', () async {
      final runner = runnerFor('biquge_html.json');
      final results = await runner.explore(page: 3);
      expect(results.map((r) => r.title).toList(), ['玄幻', '排行']);
      expect(results.first.books.first.name, '遮天');
      expect(results[1].books.first.name, '遮天');
      expect(
        requestsTo('/sort/xuanhuan').single['query'],
        {'page': '3'},
      );
    });

    test('详情字段与相对地址绝对化', () async {
      final runner = runnerFor('biquge_html.json');
      final book = await runner.getBookInfo('$baseUrl/book/1001/');
      expect(book.name, '遮天');
      expect(book.author, '辰东');
      expect(book.category, '玄幻');
      expect(book.words, '120万字');
      expect(book.latestChapter, '第一章 星空');
      expect(book.introduction, '冰冷与黑暗并存的宇宙深处。\n九龙拉棺，究竟是回归，还是启程？');
      expect(book.cover, '$baseUrl/cover/1001.jpg');
      expect(book.catalogueUrl, '$baseUrl/toc/1001.html');
    });

    test('分页目录解析', () async {
      final runner = runnerFor('biquge_html.json');
      final chapters = await runner.getChapters('$baseUrl/toc/1001.html');
      expect(chapters.map((c) => c.name).toList(), [
        '第一章 星空',
        '第二章 荒古禁地',
        '第三章 青铜古棺',
      ]);
      expect(chapters.map((c) => c.url).toList(), [
        '$baseUrl/chapter/1001/1.html',
        '$baseUrl/chapter/1001/2.html',
        '$baseUrl/chapter/1001/3.html',
      ]);
    });

    test('正文分页、HTML 格式化与 replaceRegex 清洗', () async {
      final runner = runnerFor('biquge_html.json');
      final content = await runner.getContent(
        url: '$baseUrl/chapter/1001/1.html',
        title: '第一章 星空',
      );
      expect(content, contains('正文第一段。'));
      expect(content, contains('正文第二段。'));
      expect(content, contains('第二页内容。'));
      expect(content, isNot(contains('笔趣阁')));
    });
  });

  group('JSON 接口语料', () {
    test('POST JSON 搜索与字段解析', () async {
      final runner = runnerFor('json_api.json', sourceId: 12);
      final books = await runner.search('测试', page: 2);
      final request = lastRequest('/api/search');
      expect(request['method'], 'POST');
      expect(
        (request['headers'] as Map)['x-api'],
        'v1',
      );
      expect(jsonDecode(request['body'] as String), {
        'keyword': '测试',
        'page': 2,
      });
      expect(books, hasLength(1));
      final book = books.single;
      expect(book.name, '接口小说');
      expect(book.author, '接口作者');
      expect(book.category, '玄幻,热血');
      expect(book.words, '8.8万字');
      expect(book.latestChapter, '第三章 接口');
      expect(book.introduction, '这是接口返回的简介。');
      expect(book.cover, '$baseUrl/cover/201.jpg');
      expect(book.url, '$baseUrl/book/201');
      expect(book.updatedAt, '2024-07-01');
      expect(book.sourceId, 12);
    });

    test('JS 发现分类通过 java.ajax/URL 规则分页', () async {
      final runner = runnerFor('json_api.json');
      final results = await runner.explore(page: 3);
      expect(results.map((r) => r.title).toList(), ['分类A']);
      expect(results.single.books.single.name, '列表书');
      expect(results.single.books.single.author, '列表作者');
      expect(results.single.books.single.url, '$baseUrl/book/202');
      expect(lastRequest('/api/list')['query'], {
        'channel': 'a',
        'page': '3',
      });
    });

    test('JSON 详情、目录与分页正文', () async {
      final runner = runnerFor('json_api.json');
      final book = await runner.getBookInfo('$baseUrl/book/201');
      expect(book.name, '接口小说');
      expect(book.author, '接口作者');
      expect(book.category, '玄幻,热血');
      expect(book.words, '8.8万字');
      expect(book.latestChapter, '第三章 接口');
      expect(book.introduction, '这是接口返回的简介。');
      expect(book.cover, '$baseUrl/cover/201.jpg');
      expect(book.catalogueUrl, '$baseUrl/toc/201');
      expect(book.updatedAt, '2024-07-01');

      final chapters = await runner.getChapters('$baseUrl/toc/201');
      expect(chapters.map((c) => c.name).toList(), ['第一章 接口', '第二章 接口']);
      expect(chapters.map((c) => c.url).toList(), [
        '$baseUrl/chapter/201/1',
        '$baseUrl/chapter/201/2',
      ]);

      final content = await runner.getContent(
        url: '$baseUrl/chapter/201/1',
        title: '第一章 接口',
      );
      expect(content, contains('接口正文第一页。'));
      expect(content, contains('接口正文第二页。'));
    });
  });

  group('XPath 与 jsLib 语料', () {
    test('搜索使用 jsLib 清理书名', () async {
      final runner = runnerFor('xpath_js_lib.json');
      final books = await runner.search('星', page: 1);
      expect(lastRequest('/xsearch')['query'], {'kw': '星', 'p': '1'});
      expect(books.map((b) => b.name).toList(), ['星辰', '海月']);
      expect(books.map((b) => b.author).toList(), ['林某', '江某']);
      expect(books.map((b) => b.url).toList(), [
        '$baseUrl/xbook/301.html',
        '$baseUrl/xbook/302.html',
      ]);
    });

    test('详情与目录使用 jsLib、preUpdateJs 与 formatJs', () async {
      final runner = runnerFor('xpath_js_lib.json');
      final book = await runner.getBookInfo('$baseUrl/xbook/301.html');
      expect(book.name, '星辰');
      expect(book.author, '林某');
      expect(book.introduction, '星河尽头的故事。');
      expect(book.cover, '$baseUrl/xcover/301.jpg');
      expect(book.catalogueUrl, '$baseUrl/xtoc/301.html');

      final chapters = await runner.getChapters('$baseUrl/xtoc/301.html');
      expect(chapters.map((c) => c.name).toList(), [
        '[1]第一章 星启',
        '[2]第二章 月落',
      ]);
      expect(chapters.map((c) => c.url).toList(), [
        '$baseUrl/xchapter/first.html',
        '$baseUrl/xchapter/second.html',
      ]);
    });

    test('XPath 正文规则格式化换行', () async {
      final runner = runnerFor('xpath_js_lib.json');
      final content = await runner.getContent(
        url: '$baseUrl/xchapter/first.html',
        title: '第一章 星启',
      );
      expect(content, contains('正文第一行'));
      expect(content, contains('正文第二行'));
    });

    test('JSON 映射形式的远程 jsLib 会被下载并注入', () async {
      final source = LegadoBookSource.fromJson(<String, dynamic>{
        'bookSourceUrl': baseUrl,
        'bookSourceName': '远程 JS 库',
        'searchUrl': '$baseUrl/xsearch?kw={{key}}&p={{page}}',
        'jsLib': jsonEncode({'util': '$baseUrl/static/lib.js'}),
        'ruleSearch': {
          'bookList': "//div[@class='item']",
          'name': "//h3/a/text()@js:remoteTitle(result)",
          'author': "//span[@class='author']/text()##作者：",
          'bookUrl': "//h3/a/@href",
        },
      });
      final runner = LegadoFlowRunner(engine: engine, source: source);
      final books = await runner.search('测试');
      expect(requestsTo('/static/lib.js'), hasLength(1));
      expect(books.map((b) => b.name).toList(), ['远程:《星辰》', '远程:《海月》']);
    });
  });

  group('WebView 规则语料', () {
    test('@webJs 正文规则通过 WebView 执行', () async {
      final runner = runnerFor('webview_content.json');
      final books = await runner.search('云');
      expect(books.single.name, '云海之上');
      expect(books.single.url, '$baseUrl/wbook/401.html');

      final book = await runner.getBookInfo('$baseUrl/wbook/401.html');
      expect(book.name, '云海之上');
      expect(book.author, '白某');
      expect(book.catalogueUrl, '$baseUrl/wtoc/401.html');

      final chapters = await runner.getChapters('$baseUrl/wtoc/401.html');
      expect(chapters.single.name, '第一章 云端');
      expect(chapters.single.url, '$baseUrl/wchapter/401/1.html');

      final content = await runner.getContent(
        url: chapters.single.url,
        title: chapters.single.name,
      );
      expect(content, contains('由 WebView 脚本提取的正文。'));
      final webRequest = webViewRunner.requests.single;
      expect(webRequest.isRule, isTrue);
      expect(webRequest.html, contains('id="content"'));
      expect(
        webRequest.javaScript,
        contains("document.querySelector('#content').innerText"),
      );
    });
  });

  group('补充兼容回归', () {
    test('class 选择器支持多个类名（如 class.dir clear）', () {
      const html = '<div class="dir clear"><ul><li><a href="/1">第一章</a></li>'
          '<li><a href="/2">第二章</a></li></ul></div>';
      final rule = AnalyzeRule(content: html);
      final items = rule.getElements('class.dir clear@li');
      expect(items, hasLength(2));
      expect(rule.getString('a@text', content: items.first), '第一章');
      expect(rule.getStringList('class.dir clear@tag.a@href'), [
        '/1',
        '/2',
      ]);
    });

    test('搜索地址 @js 调用 java.ajax 并重放', () async {
      final map = loadSourceMap('biquge_html.json');
      map['searchUrl'] =
          "@js: JSON.parse(java.ajax(source.getKey() + '/api/url')).url";
      final source = LegadoBookSource.fromJson(map);
      final runner = LegadoFlowRunner(engine: engine, source: source);
      final books = await runner.search('任意');
      expect(books.first.name, '遮天');
      expect(lastRequest('/search.php')['query'], {'q': 'ajax', 'page': '1'});
    });

    test('正文 WebView 请求在未指定 webJs 时回退到 contentRule.webJs', () async {
      webViewRunner.handler = (request) => LegadoWebViewResult(
            url: request.url,
            body: '<div id="content">WebView 回退正文。</div>',
          );
      final map = loadSourceMap('biquge_html.json');
      (map['ruleToc'] as Map)['chapterUrl'] =
          'tag.a@href@js:result + \',{"webView":true}\'';
      (map['ruleContent'] as Map)['webJs'] =
          'document.querySelector("#content").innerHTML';
      final source = LegadoBookSource.fromJson(map);
      final runner = LegadoFlowRunner(engine: engine, source: source);
      final chapters = await runner.getChapters('$baseUrl/toc/1001.html');
      expect(
          chapters.first.url, '$baseUrl/chapter/1001/1.html,{"webView":true}');
      final content = await runner.getContent(
        url: chapters.first.url,
        title: chapters.first.name,
      );
      expect(content, contains('WebView 回退正文。'));
      final webRequest = webViewRunner.requests.single;
      expect(webRequest.javaScript,
          'document.querySelector("#content").innerHTML');
      expect(webRequest.url, '$baseUrl/chapter/1001/1.html');
    });
  });

  group('端到端调试回归', () {
    test('笔趣阁语料完整调试流程输出四个阶段', () async {
      final map = loadSourceMap('biquge_html.json');
      final source = LegadoBookSource.fromJson(map);
      final entity = SourceCodec.fromLegado(source)..id = 21;
      final results = await engine.debug(entity, credential: '遮天').toList();
      expect(results.map((r) => r.title).toList(), ['搜索', '详情', '目录', '正文']);
      final search = jsonDecode(results[0].json) as List;
      expect((search.first as Map)['name'], '遮天');
      final info = jsonDecode(results[1].json) as Map;
      expect(info['name'], '遮天');
      final toc = jsonDecode(results[2].json) as List;
      expect(toc, hasLength(3));
      final content = jsonDecode(results[3].json) as Map;
      expect(content['content'], contains('正文第一段。'));
      expect(content['content'], contains('第二页内容。'));
    });

    test('所有语料均可用 Source 接口驱动', () async {
      final biqugeSource = loadSource('biquge_html.json');
      final biquge = schema.Source()
        ..id = 31
        ..name = biqugeSource.bookSourceName
        ..url = biqugeSource.bookSourceUrl
        ..engine = 'legado'
        ..rawSource = jsonEncode(biqugeSource.toJson());
      final search = await engine.search(biquge, '遮天');
      expect(search, hasLength(2));
      final info = await engine.getInformation(biquge, search.first.url);
      expect(info.catalogueUrl, '$baseUrl/toc/1001.html');
      final chapters =
          await engine.getChapters(biquge, info.catalogueUrl).toList();
      expect(chapters, hasLength(3));
      final content = await engine.getContent(
        biquge,
        url: chapters.first.url,
        title: chapters.first.name,
      );
      expect(content, contains('第二页内容。'));

      final jsonLegado = loadSource('json_api.json');
      final jsonSource = schema.Source()
        ..id = 32
        ..name = jsonLegado.bookSourceName
        ..url = jsonLegado.bookSourceUrl
        ..engine = 'legado'
        ..rawSource = jsonEncode(jsonLegado.toJson());
      final explore = await engine.getExplore(jsonSource);
      expect(explore.single.title, '分类A');
      final jsonSearch = await engine.search(jsonSource, '接口');
      expect(jsonSearch.single.name, '接口小说');
    });
  });
}
