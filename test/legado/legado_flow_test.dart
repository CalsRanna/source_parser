import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:source_parser/legado/flow/legado_entity_mapper.dart';
import 'package:source_parser/legado/flow/legado_flow_format.dart';
import 'package:source_parser/legado/flow/legado_flow_runner.dart';
import 'package:source_parser/legado/legado_source_engine.dart';
import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/model/chapter_entity.dart';
import 'package:source_parser/model/source_entity.dart';
import 'package:source_parser/schema/book.dart';
import 'package:source_parser/schema/source.dart';

import 'quickjs_test_helper.dart';

void main() {
  setUpAll(ensureQuickJsLibrary);

  late HttpServer server;
  late String baseUrl;
  late List<Map<String, String>> queryLog;
  var apiCounter = 0;

  Future<void> writeHtml(HttpResponse response, String html) async {
    response.headers.contentType =
        ContentType('text', 'html', charset: 'utf-8');
    response.write(html);
    await response.close();
  }

  setUp(() async {
    queryLog = [];
    apiCounter = 0;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://${server.address.address}:${server.port}';
    server.listen((request) async {
      final path = request.uri.path;
      final response = request.response;
      switch (path) {
        case '/search':
        case '/explore/1':
        case '/explore/2':
          queryLog.add(Map.of(request.uri.queryParameters));
          await writeHtml(response, _searchHtml);
        case '/search-empty':
          await writeHtml(response, '<div class="list"></div>');
        case '/detail/1':
        case '/book/1':
          await writeHtml(response, _detailHtml);
        case '/book/2':
          await writeHtml(
            response,
            _detailHtml.replaceAll('斗破苍穹 作者：天蚕土豆', '完美世界 辰东 著'),
          );
        case '/toc/1':
          await writeHtml(response, _tocPage1);
        case '/toc/debug':
          await writeHtml(response, _tocDebug);
        case '/toc/2':
          await writeHtml(response, _tocPage2);
        case '/chapter/1':
          await writeHtml(response, _chapter1Html);
        case '/chapter/1_2':
          await writeHtml(response, _chapter1Page2);
        case '/chapter/2':
          await writeHtml(response, _chapterSubHtml);
        case '/chapter/advanced':
          await writeHtml(response, _advancedChapterHtml);
        case '/toc/vip':
          await writeHtml(response, _tocVipHtml);
        case '/api/event':
          response.write('event-ok');
          await response.close();
        case '/api/toc':
          response.headers.contentType = ContentType.json;
          response.write(jsonEncode([
            {'title': '来自书籍ID的章节', 'url': '$baseUrl/chapter/1'},
          ]));
          await response.close();
        case '/api/pay':
          response.headers.contentType = ContentType.json;
          response.write(jsonEncode({
            'ok': true,
            'chapter': request.uri.queryParameters['c'] ?? '',
            'book': request.uri.queryParameters['b'] ?? '',
          }));
          await response.close();
        case '/api/tag':
          response.headers.contentType = ContentType.json;
          response.write(jsonEncode({'tag': '接口'}));
          await response.close();
        case '/api/counter':
          apiCounter++;
          response.headers.contentType = ContentType.json;
          response.write(jsonEncode({'count': apiCounter}));
          await response.close();
        case '/api/content':
          response.headers.contentType = ContentType.json;
          response.write(jsonEncode({'text': '来自接口的正文'}));
          await response.close();
        default:
          response.statusCode = 404;
          await writeHtml(response, 'not found');
      }
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  Map<String, dynamic> searchSourceJson({
    String? searchUrl,
    String bookList = 'class.item',
    String name = 'class.name@text',
    String? extraRules,
  }) {
    return <String, dynamic>{
      'bookSourceUrl': baseUrl,
      'bookSourceName': '测试源',
      'searchUrl': searchUrl ?? '$baseUrl/search?key={{key}}&page={{page}}',
      'ruleSearch': <String, dynamic>{
        'bookList': bookList,
        'name': name,
        'author': 'class.author@text',
        'kind': 'class.kind@text',
        'wordCount': 'class.words@text',
        'lastChapter': 'class.latest@text',
        'intro': 'class.intro@text',
        'coverUrl': 'class.cover@src',
        'bookUrl': 'class.link@href',
        if (extraRules != null) 'updateTime': extraRules,
      },
      'ruleBookInfo': <String, dynamic>{
        'name': 'class.name@text',
        'author': 'class.author@text',
        'kind': 'class.kind@text',
        'wordCount': 'class.words@text',
        'lastChapter': 'class.latest@text',
        'intro': 'class.intro@html',
        'coverUrl': 'class.cover@src',
        'tocUrl': 'class.toc@href',
      },
      'ruleToc': <String, dynamic>{
        'chapterList': 'class.chapter',
        'chapterName': 'class.name@text',
        'chapterUrl': 'tag.a@href',
        'isVolume': 'class.volume@text',
        'nextTocUrl': 'class.next@href',
      },
      'ruleContent': <String, dynamic>{
        'content': 'id.content@html',
        'nextContentUrl': 'class.next@href',
      },
    };
  }

  LegadoBookSource sourceFrom(Map<String, dynamic> json) {
    return LegadoBookSource.fromJson(json);
  }

  Source schemaSource(Map<String, dynamic> json, {int id = 0}) {
    return Source()
      ..id = id
      ..name = json['bookSourceName'] as String? ?? ''
      ..url = json['bookSourceUrl'] as String? ?? ''
      ..engine = 'legado'
      ..rawSource = jsonEncode(json);
  }

  SourceEntity entityFrom(Map<String, dynamic> json, {int id = 0}) {
    return SourceEntity()
      ..id = id
      ..name = json['bookSourceName'] as String? ?? ''
      ..url = json['bookSourceUrl'] as String? ?? ''
      ..enabled = true
      ..engine = 'legado'
      ..rawSource = jsonEncode(json);
  }

  group('搜索', () {
    test('解析列表字段、格式化、绝对化、去重并传递分页参数', () async {
      final json = searchSourceJson(extraRules: 'class.time@text');
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
        sourceId: 3,
      );
      final trace = LegadoFlowTrace();
      final books = await runner.search('测试', page: 1, trace: trace);

      expect(queryLog.single, {'key': '测试', 'page': '1'});
      expect(trace.searchHtml, contains('斗破苍穹'));
      expect(books, hasLength(2));

      final first = books.first;
      expect(first.name, '斗破苍穹');
      expect(first.author, '天蚕土豆');
      expect(first.category, '玄幻');
      expect(first.words, '12.3万字');
      expect(first.latestChapter, '第一章 陨落的天才');
      expect(first.introduction, '这里是简介');
      expect(first.cover, '$baseUrl/cover/1.jpg');
      expect(first.covers, ['$baseUrl/cover/1.jpg']);
      expect(first.url, '$baseUrl/book/1');
      expect(first.updatedAt, '2024-01-01');
      expect(first.sourceId, 3);

      final second = books[1];
      expect(second.name, '完美世界');
      expect(second.author, '辰东');
      expect(second.words, '5万字');
      expect(second.url, '$baseUrl/book/2');

      final pageTwo = await runner.search('测试', page: 2);
      expect(pageTwo, hasLength(2));
      expect(queryLog.last, {'key': '测试', 'page': '2'});
    });

    test('bookList 以 - 开头时反转结果', () async {
      final json = searchSourceJson(bookList: '-class.item');
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final books = await runner.search('测试');
      expect(books.map((book) => book.name).toList(), ['完美世界', '斗破苍穹']);
    });

    test('列表规则为空时按详情页解析出单本书', () async {
      final json = searchSourceJson(
        searchUrl: '$baseUrl/detail/1',
        bookList: '',
      );
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final books = await runner.search('任意');
      expect(books, hasLength(1));
      expect(books.first.name, '斗破苍穹');
      expect(books.first.author, '天蚕土豆');
      expect(books.first.catalogueUrl, '$baseUrl/toc/1');
    });

    test('bookUrlPattern 匹配当前地址时按详情页解析', () async {
      final json = searchSourceJson(searchUrl: '$baseUrl/detail/1')
        ..['bookUrlPattern'] = '${RegExp.escape(baseUrl)}/detail/\\d+';
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final books = await runner.search('任意');
      expect(books, hasLength(1));
      expect(books.first.name, '斗破苍穹');
      expect(books.first.cover, '$baseUrl/cover/detail.jpg');
    });

    test('搜索规则中的 JS 可以通过 java.ajax 请求接口', () async {
      final json = searchSourceJson(
        name:
            "class.name@text@js:JSON.parse(java.ajax(source.bookSourceUrl + '/api/tag')).tag + ':' + result",
      );
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final books = await runner.search('测试');
      expect(books.first.name, '接口:斗破苍穹');
      expect(books[1].name, '接口:完美世界');
    });

    test('source 变量在多次操作间保持', () async {
      final json = searchSourceJson(
        name: "class.name@text@js:var n = source.get('hits') || 0; "
            "n++; source.put('hits', n); '#' + n + ':' + result",
      );
      final engine = LegadoSourceEngine.instance;
      final source = sourceFrom(json);
      final runner = LegadoFlowRunner(engine: engine, source: source);
      final first = await runner.search('测试');
      expect(first.first.name, '#1:斗破苍穹');
      // 每条列表项（包括随后被去重的重复项）都会执行一次规则。
      final second = await runner.search('测试');
      expect(second.first.name, '#4:斗破苍穹');

      // 同一个书源创建新的 runner 时仍共享变量。
      final another = LegadoFlowRunner(engine: engine, source: source);
      final third = await another.search('测试');
      expect(third.first.name, '#7:斗破苍穹');
    });

    test('搜索地址为空时抛出错误', () async {
      final json = searchSourceJson()..['searchUrl'] = '';
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      expect(() => runner.search('测试'), throwsStateError);
    });
  });

  group('发现', () {
    test('解析 @js JSON 分类并按 ruleExplore 解析列表', () async {
      final json = searchSourceJson()
        ..['exploreUrl'] =
            '@js: JSON.stringify([{"title":"男性","url":source.bookSourceUrl + "/explore/1?page={{page}}"},{"title":"女性","url":source.bookSourceUrl + "/explore/2"},{"title":"搜索","url":source.bookSourceUrl + "/x","type":"search"}])'
        ..['ruleExplore'] = <String, dynamic>{
          'bookList': 'class.item',
          'name': 'class.name@text',
          'author': 'class.author@text',
          'bookUrl': 'class.link@href',
        };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final results = await runner.explore(page: 2);
      expect(results.map((r) => r.title).toList(), ['男性', '女性']);
      for (final result in results) {
        expect(result.layout, 'grid');
        expect(result.books.map((b) => b.name).toList(), ['斗破苍穹', '完美世界']);
      }
      expect(queryLog.first['page'], '2');
      expect(queryLog[1]['page'], isNull);
    });

    test('支持 标题::链接 分类并回退到 ruleSearch', () async {
      final json = searchSourceJson()
        ..['exploreUrl'] = '分类一::$baseUrl/explore/1&&分类二::$baseUrl/explore/2'
        ..['ruleExplore'] = <String, dynamic>{'bookList': ''};
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final results = await runner.explore();
      expect(results.map((r) => r.title).toList(), ['分类一', '分类二']);
      expect(results.first.books, hasLength(2));
      expect(results.first.books.first.url, '$baseUrl/book/1');
    });

    test('单个分类失败时返回空书籍列表', () async {
      final json = searchSourceJson()
        ..['exploreUrl'] =
            '正常::$baseUrl/explore/1\n异常::@js: (function(){ throw new Error("boom"); })()'
        ..['ruleExplore'] = <String, dynamic>{
          'bookList': 'class.item',
          'name': 'class.name@text',
          'bookUrl': 'class.link@href',
        };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final results = await runner.explore();
      expect(results, hasLength(2));
      expect(results[0].books, isNotEmpty);
      expect(results[1].title, '异常');
      expect(results[1].books, isEmpty);
    });

    test('exploreUrl 为空时无分类', () async {
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(searchSourceJson()..['exploreUrl'] = ''),
      );
      expect(await runner.explore(), isEmpty);
    });

    test('分页分类返回 key 与 hasMore，非分页分类不翻页', () async {
      final json = searchSourceJson()
        ..['exploreUrl'] =
            '可翻页::$baseUrl/explore/1?page={{page}}&&固定::$baseUrl/explore/2'
        ..['ruleExplore'] = <String, dynamic>{
          'bookList': 'class.item',
          'name': 'class.name@text',
          'bookUrl': 'class.link@href',
        };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final results = await runner.explore(page: 2);
      expect(results, hasLength(2));
      expect(results[0].key, '$baseUrl/explore/1?page={{page}}');
      expect(results[0].hasMore, isTrue);
      expect(results[1].key, '$baseUrl/explore/2');
      expect(results[1].hasMore, isFalse);
      expect(
        queryLog.map((entry) => entry['page']).toList(),
        ['2', isNull],
      );
    });

    test('onlyPaging 只请求带页码占位符的分类', () async {
      final json = searchSourceJson()
        ..['exploreUrl'] =
            '可翻页::$baseUrl/explore/1?page={{page}}&&固定::$baseUrl/explore/2'
        ..['ruleExplore'] = <String, dynamic>{
          'bookList': 'class.item',
          'name': 'class.name@text',
          'bookUrl': 'class.link@href',
        };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final results = await runner.explore(page: 3, onlyPaging: true);
      expect(results.map((r) => r.title).toList(), ['可翻页']);
      expect(queryLog, hasLength(1));
      expect(queryLog.single['page'], '3');
    });

    test('exploreCategory 按分类 key 单独加载指定页', () async {
      final json = searchSourceJson()
        ..['exploreUrl'] =
            '分类一::$baseUrl/explore/1?page={{page}}&&分类二::$baseUrl/explore/2?page={{page}}'
        ..['ruleExplore'] = <String, dynamic>{
          'bookList': 'class.item',
          'name': 'class.name@text',
          'bookUrl': 'class.link@href',
        };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final books = await runner.exploreCategory(
        '$baseUrl/explore/2?page={{page}}',
        page: 4,
      );
      expect(books, hasLength(2));
      expect(queryLog, hasLength(1));
      expect(queryLog.single['page'], '4');

      final missing = await runner.exploreCategory('$baseUrl/unknown', page: 2);
      expect(missing, isEmpty);
      expect(queryLog, hasLength(1));
    });
  });

  group('详情', () {
    test('解析详情字段并计算封面与目录地址', () async {
      final json = searchSourceJson();
      json['ruleBookInfo'] = <String, dynamic>{
        'init': 'id.info',
        'name': 'class.name@text',
        'author': 'class.author@text',
        'kind': 'class.kind@text',
        'wordCount': 'class.words@text',
        'lastChapter': 'class.latest@text',
        'intro': 'class.intro@html',
        'coverUrl': 'class.cover@src',
        'tocUrl': 'class.toc@href',
        'updateTime': 'class.update@text',
      };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
        sourceId: 4,
      );
      final trace = LegadoFlowTrace();
      final book = await runner.getBookInfo('$baseUrl/detail/1', trace: trace);
      expect(trace.informationHtml, contains('id="info"'));
      expect(book.name, '斗破苍穹');
      expect(book.author, '天蚕土豆');
      expect(book.category, '玄幻');
      expect(book.words, '530万');
      expect(book.latestChapter, '第一章 陨落的天才');
      expect(book.introduction, '这里是简介\n第二段简介');
      expect(book.cover, '$baseUrl/cover/detail.jpg');
      expect(book.covers, ['$baseUrl/cover/detail.jpg']);
      expect(book.catalogueUrl, '$baseUrl/toc/1');
      expect(book.url, '$baseUrl/detail/1');
      expect(book.updatedAt, '2024-05-01');
      expect(book.sourceId, 4);
    });

    test('tocUrl 为空时回退到详情地址', () async {
      final json = searchSourceJson();
      json['ruleBookInfo'] = <String, dynamic>{
        'name': 'class.name@text',
        'author': 'class.author@text',
      };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final book = await runner.getBookInfo('$baseUrl/detail/1');
      expect(book.name, '斗破苍穹');
      expect(book.catalogueUrl, '$baseUrl/detail/1');
      expect(book.cover, isEmpty);
    });
  });

  group('目录', () {
    test('解析分页目录、卷标题、相对地址与选项并执行 formatJs', () async {
      final json = searchSourceJson();
      json['ruleToc'] = <String, dynamic>{
        'chapterList': 'class.chapter',
        'chapterName': 'class.name@text',
        'chapterUrl': 'tag.a@href',
        'isVolume': 'class.volume@text',
        'nextTocUrl': 'class.next@href',
        'formatJs': '"[" + index + "]" + title',
      };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final trace = LegadoFlowTrace();
      final chapters = await runner.getChapters(
        '$baseUrl/toc/1',
        trace: trace,
      );
      expect(trace.catalogueHtml, contains('第一卷 少年'));
      expect(chapters.map((c) => c.name).toList(), [
        '[1]第一卷 少年',
        '[2]第一章 陨落',
        '[3]第二章 突破',
        '[4]第三章 高潮',
        '[5]第四章 尾声',
      ]);
      expect(chapters[0].url, '$baseUrl/toc/1');
      expect(chapters[1].url, '$baseUrl/chapter/1');
      expect(chapters[2].url, '$baseUrl/chapter/2,{"webView":true}');
      expect(chapters[3].url, '$baseUrl/chapter/3');
      expect(chapters[4].url, '$baseUrl/chapter/4');
    });

    test('目录规则中的 JS 使用传入的 bookUrl 作为 book.bookUrl', () async {
      final json = searchSourceJson();
      json['ruleToc'] = <String, dynamic>{
        'chapterList':
            r'''@js:JSON.parse(java.ajax(book.bookUrl.replace('/book/1', '') + '/api/toc'))''',
        'chapterName': 'title',
        'chapterUrl': 'url',
      };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final chapters = await runner.getChapters(
        '$baseUrl/toc/1',
        bookUrl: '$baseUrl/book/1',
      );
      expect(chapters.map((c) => c.name).toList(), ['来自书籍ID的章节']);
    });

    test('chapterList 以 - 开头时在分页合并后反转', () async {
      final json = searchSourceJson();
      json['ruleToc'] = <String, dynamic>{
        'chapterList': '-class.chapter',
        'chapterName': 'class.name@text',
        'chapterUrl': 'tag.a@href',
        'isVolume': 'class.volume@text',
        'nextTocUrl': 'class.next@href',
      };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final chapters = await runner.getChapters('$baseUrl/toc/1');
      expect(chapters.map((c) => c.name).toList(), [
        '第四章 尾声',
        '第三章 高潮',
        '第二章 突破',
        '第一章 陨落',
        '第一卷 少年',
      ]);
      expect(chapters.first.url, '$baseUrl/chapter/4');
      expect(chapters.last.url, '$baseUrl/toc/1');
    });

    test('preUpdateJs 可修改 book 绑定供规则读取', () async {
      final json = searchSourceJson();
      json['ruleToc'] = <String, dynamic>{
        'preUpdateJs': "book.putVariable('pre', 'YES')",
        'chapterList': 'class.chapter',
        'chapterName':
            "class.name@text@js:(book.getVariable('pre') || 'raw') + ':' + result",
        'chapterUrl': 'tag.a@href',
      };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final chapters = await runner.getChapters('$baseUrl/toc/1');
      expect(chapters.first.name, 'YES:第一卷 少年');
    });
  });

  group('正文', () {
    test('格式化正文、反转义实体并跟随单链下一页', () async {
      final json = searchSourceJson();
      json['ruleContent'] = <String, dynamic>{
        'content': 'id.content@html',
        'nextContentUrl': 'class.next@href',
      };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final trace = LegadoFlowTrace();
      final content = await runner.getContent(
        url: '$baseUrl/chapter/1',
        title: '第一章 陨落',
        trace: trace,
      );
      expect(trace.contentHtml, contains('第一段'));
      expect(content, contains('第一段 文字'));
      expect(content, contains('第二段 <tag>'));
      expect(content, contains('第二页正文'));
    });

    test('subContent 拼接副文并应用 replaceRegex 缩进', () async {
      final json = searchSourceJson();
      json['ruleContent'] = <String, dynamic>{
        'content': 'id.content@html',
        'subContent': 'id.sub@text',
        'replaceRegex': '##广告##',
      };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final content = await runner.getContent(
        url: '$baseUrl/chapter/2',
        title: '第二章 突破',
      );
      expect(content, isNot(contains('广告')));
      expect(content, contains('正文内容'));
      expect(content, contains('副文内容'));
      for (final line in content.split('\n')) {
        expect(line.startsWith('　　'), isTrue, reason: 'line: $line');
      }
    });

    test('content 规则为空时直接返回章节地址', () async {
      final json = searchSourceJson();
      json['ruleContent'] = <String, dynamic>{'content': ''};
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final content = await runner.getContent(
        url: '$baseUrl/chapter/1',
        title: '第一章',
      );
      expect(content, '$baseUrl/chapter/1');
    });

    test('内容规则可使用 @js 与 java.ajax', () async {
      final json = searchSourceJson();
      json['ruleContent'] = <String, dynamic>{
        'content':
            "@js: JSON.parse(java.ajax(source.bookSourceUrl + '/api/content')).text",
      };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final content = await runner.getContent(
        url: '$baseUrl/chapter/1',
        title: '第一章',
      );
      expect(content, contains('来自接口的正文'));
    });

    test('解析结果为空时抛出错误', () async {
      final json = searchSourceJson();
      json['ruleContent'] = <String, dynamic>{'content': 'id.missing@html'};
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      expect(
        () => runner.getContent(url: '$baseUrl/chapter/1', title: '第一章'),
        throwsStateError,
      );
    });
  });

  group('引擎流程接口', () {
    test('通过 Source 调用搜索、发现、详情、目录、正文', () async {
      final json = searchSourceJson(extraRules: 'class.time@text');
      json['exploreUrl'] = '[{"title":"推荐","url":"$baseUrl/explore/1"}]';
      json['ruleExplore'] = <String, dynamic>{
        'bookList': 'class.item',
        'name': 'class.name@text',
        'author': 'class.author@text',
        'bookUrl': 'class.link@href',
      };
      json['ruleBookInfo'] = <String, dynamic>{
        'init': 'id.info',
        'name': 'class.name@text',
        'author': 'class.author@text',
        'coverUrl': 'class.cover@src',
        'tocUrl': 'class.toc@href',
      };
      final engine = LegadoSourceEngine.instance;
      final source = schemaSource(json, id: 9);

      final books = await engine.search(source, '测试');
      expect(books, hasLength(2));
      expect(books.first.sourceId, 9);

      final explore = await engine.getExplore(source);
      expect(explore.single.title, '推荐');
      expect(explore.single.books.first.name, '斗破苍穹');

      final info = await engine.getInformation(source, '$baseUrl/book/1');
      expect(info.name, '斗破苍穹');
      expect(info.catalogueUrl, '$baseUrl/toc/1');

      final chapters =
          await engine.getChapters(source, '$baseUrl/toc/1').toList();
      expect(chapters.map((c) => c.name).toList(), [
        '第一卷 少年',
        '第一章 陨落',
        '第二章 突破',
        '第三章 高潮',
        '第四章 尾声',
      ]);

      final content = await engine.getContent(
        source,
        url: '$baseUrl/chapter/1',
        title: '第一章 陨落',
      );
      expect(content, contains('第二页正文'));
    });

    test('调试流依次输出搜索、详情、目录、正文', () async {
      final json = searchSourceJson(extraRules: 'class.time@text');
      json['ruleBookInfo'] = <String, dynamic>{
        'init': 'id.info',
        'name': 'class.name@text',
        'author': 'class.author@text',
        'intro': 'class.intro@html',
        'coverUrl': 'class.cover@src',
        'tocUrl': "@js: '$baseUrl/toc/debug'",
      };
      final engine = LegadoSourceEngine.instance;
      final results = await engine
          .debug(entityFrom(json, id: 7), credential: '自定义')
          .toList();
      expect(queryLog.first['key'], '自定义');
      expect(results.map((r) => r.title).toList(), ['搜索', '详情', '目录', '正文']);

      for (final result in results) {
        expect(result.html, isNotEmpty);
        expect(result.length, result.html.length);
      }

      final searchJson = jsonDecode(results[0].json) as List;
      expect(searchJson, hasLength(2));
      expect((searchJson.first as Map)['name'], '斗破苍穹');

      final infoJson = jsonDecode(results[1].json) as Map;
      expect(infoJson['name'], '斗破苍穹');
      expect(infoJson['catalogue_url'], '$baseUrl/toc/debug');

      final tocJson = jsonDecode(results[2].json) as List;
      expect(tocJson, hasLength(2));
      expect((tocJson.first as Map)['name'], '第一章 陨落');

      final contentJson = jsonDecode(results[3].json) as Map;
      expect(contentJson['content'], contains('第一段 文字'));
      expect(contentJson['content'], contains('第二页正文'));
    });

    test('调试默认使用“都市”作为搜索关键字', () async {
      final json = searchSourceJson();
      final engine = LegadoSourceEngine.instance;
      await engine.debug(entityFrom(json)).toList();
      expect(queryLog.first['key'], '都市');
    });

    test('调试优先使用 ruleSearch.checkKeyWord 作为搜索关键字', () async {
      final json = searchSourceJson();
      (json['ruleSearch'] as Map<String, dynamic>)['checkKeyWord'] = '诡秘';
      final engine = LegadoSourceEngine.instance;
      await engine.debug(entityFrom(json)).toList();
      expect(queryLog.first['key'], '诡秘');
    });

    test('调试中显式传入的关键字优先于 checkKeyWord', () async {
      final json = searchSourceJson();
      (json['ruleSearch'] as Map<String, dynamic>)['checkKeyWord'] = '诡秘';
      final engine = LegadoSourceEngine.instance;
      await engine.debug(entityFrom(json), credential: '自定义').toList();
      expect(queryLog.first['key'], '自定义');
    });

    test('checkKeyWord 为链接或含特殊分隔符时回退到默认关键字', () async {
      final json = searchSourceJson();
      (json['ruleSearch'] as Map<String, dynamic>)['checkKeyWord'] =
          'https://example.com/book/1';
      final engine = LegadoSourceEngine.instance;
      await engine.debug(entityFrom(json)).toList();
      expect(queryLog.first['key'], '都市');
    });

    test('调试出错时输出错误结果并终止后续阶段', () async {
      final json = searchSourceJson()..['searchUrl'] = '';
      final engine = LegadoSourceEngine.instance;
      final results = await engine.debug(entityFrom(json)).toList();
      expect(results, hasLength(1));
      expect(results.single.title, '搜索');
      final payload = jsonDecode(results.single.json) as List;
      expect(payload, hasLength(1));
      expect((payload.single as Map)['error'], contains('搜索url不能为空'));
      expect(results.single.html, contains('搜索url不能为空'));
      expect(results.single.length, results.single.html.length);
    });
  });

  group('实体映射', () {
    test('Book 映射为 BookEntity / AvailableSourceEntity / CoverEntity', () {
      final book = Book()
        ..name = '斗破苍穹'
        ..author = '天蚕土豆'
        ..category = '玄幻'
        ..cover = '$baseUrl/cover.jpg'
        ..introduction = '简介'
        ..latestChapter = '第一章'
        ..words = '12万字'
        ..url = '$baseUrl/book/1'
        ..catalogueUrl = '$baseUrl/toc/1';

      final entity = LegadoEntityMapper.toBookEntity(book, sourceId: 5);
      expect(entity.name, '斗破苍穹');
      expect(entity.author, '天蚕土豆');
      expect(entity.cover, '$baseUrl/cover.jpg');
      expect(entity.catalogueUrl, '$baseUrl/toc/1');
      expect(entity.sourceId, 5);

      final source = SourceEntity()
        ..id = 5
        ..name = '测试源'
        ..url = baseUrl
        ..engine = 'legado';
      final available = LegadoEntityMapper.toAvailableSource(book, source);
      expect(available.sourceId, 5);
      expect(available.name, '测试源');
      expect(available.url, '$baseUrl/book/1');
      expect(available.latestChapter, '第一章');

      final cover = LegadoEntityMapper.toCover(book);
      expect(cover.url, '$baseUrl/cover.jpg');
    });
  });

  group('高级规则补全', () {
    test('ruleContent.title 与 imageStyle 解析', () async {
      final json = searchSourceJson();
      json['ruleContent'] = <String, dynamic>{
        'content': 'id.content@html',
        'title': 'id.title@text',
        'imageStyle': 'FULL',
      };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final result = await runner.getContentResult(
        url: '$baseUrl/chapter/advanced',
        title: '原标题',
      );
      expect(result.title, '正文真实标题');
      expect(
        result.content,
        contains('<img src="$baseUrl/a.png" style="width:100%;height:auto;">'),
      );
      expect(
        result.content,
        contains('<img src="$baseUrl/b.png" style="width:100%;height:auto;">'),
      );

      expect(
        LegadoFlowFormat.applyImageStyle('<img src="a.png">', 'TEXT'),
        '<img src="a.png" style="max-width:100%;height:auto;">',
      );
      expect(
        LegadoFlowFormat.applyImageStyle(
          '<img src="a.png" style="width:10px">',
          'display:block;margin:auto;',
        ),
        '<img src="a.png" style="display:block;margin:auto;">',
      );
      expect(
        LegadoFlowFormat.applyImageStyle('<img src="a.png">', 'DEFAULT'),
        '<img src="a.png">',
      );
      expect(
        LegadoFlowFormat.applyImageStyle('<img src="a.png">', '0'),
        '<img src="a.png">',
      );
    });

    test('callBackJs 事件回调支持变量、jsLib 与网络重放', () async {
      final json = searchSourceJson();
      json['ruleContent'] = <String, dynamic>{
        'content': 'id.content@html',
        'callBackJs': r'''
(function(){
  if (event == 'addBookShelf') {
    source.put('lastEvent', event + ':' + result + ':' + book.bookUrl + ':' + book.name);
    return result == 'ok';
  }
  if (event == 'clickAuthor') {
    return java.ajax(source.bookSourceUrl + '/api/event') == 'event-ok';
  }
  return false;
})()
''',
      };
      final source = sourceFrom(json);
      final engine = LegadoSourceEngine.instance;

      final handled = await engine.dispatchCallbackEvent(
        source,
        'addBookShelf',
        book: {'bookUrl': '$baseUrl/book/1', 'name': '测试书'},
        result: 'ok',
      );
      expect(handled, isTrue);
      final variable = engine.sourceBindingsFor(source)['variable']?.toString();
      expect(variable, isNotNull);
      expect(variable, contains('addBookShelf:ok:$baseUrl/book/1:测试书'));

      final clicked = await engine.dispatchCallbackEvent(
        source,
        'clickAuthor',
      );
      expect(clicked, isTrue);

      final unknown = await engine.dispatchCallbackEvent(source, 'unknown');
      expect(unknown, isFalse);
    });

    test('payAction 使用章节与书籍信息完成购买', () async {
      final json = searchSourceJson();
      json['ruleContent'] = <String, dynamic>{
        'content': 'id.content@html',
        'payAction': r'''
(function(){
  var data = JSON.parse(java.ajax(
    source.bookSourceUrl + '/api/pay?c=' + encodeURIComponent(chapter.url) +
    '&b=' + encodeURIComponent(book.bookUrl)));
  return data.ok === true &&
    data.chapter === chapter.url &&
    data.book === book.bookUrl;
})()
''',
      };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final paid = await runner.payChapter(
        url: '$baseUrl/chapter/advanced',
        title: '正文真实标题',
        bookUrl: '$baseUrl/book/1',
      );
      expect(paid, isTrue);
    });

    test('目录规则 isVip 与 isPay 透传到章节模型', () async {
      final json = searchSourceJson();
      json['ruleToc'] = <String, dynamic>{
        'chapterList': 'class.chapter',
        'chapterName': 'class.name@text',
        'chapterUrl': 'tag.a@href',
        'isVip': 'class.vip@text',
        'isPay': 'class.pay@text',
      };
      final runner = LegadoFlowRunner(
        engine: LegadoSourceEngine.instance,
        source: sourceFrom(json),
      );
      final chapters = await runner.getChapters('$baseUrl/toc/vip');
      expect(chapters, hasLength(2));
      expect(chapters[0].name, 'VIP 第一章');
      expect(chapters[0].isVip, isTrue);
      expect(chapters[0].isPay, isFalse);
      expect(chapters[1].name, '付费第二章');
      expect(chapters[1].isVip, isFalse);
      expect(chapters[1].isPay, isTrue);

      final bound = LegadoEntityMapper.bindChapters(chapters, 5);
      expect(bound[0].bookId, 5);
      expect(bound[0].isVip, isTrue);
      expect(bound[1].isPay, isTrue);
      final restored = ChapterEntity.fromJson(bound[0].toJson());
      expect(restored.isVip, isTrue);
      expect(restored.copyWith(isPay: true).isPay, isTrue);
    });
  });
}

const _advancedChapterHtml = '''
<div id="title">正文真实标题</div>
<div id="content"><p>第一段正文</p><img src="/a.png"><img src="/b.png"></div>
''';

const _tocVipHtml = '''
<ul class="chapters">
  <div class="chapter"><span class="name">VIP 第一章</span><span class="vip">true</span><span class="pay">false</span><a href="/chapter/1"></a></div>
  <div class="chapter"><span class="name">付费第二章</span><span class="vip">0</span><span class="pay">1</span><a href="/chapter/2"></a></div>
</ul>
''';

const _chapter1Html = '''
<div id="content">第一段&nbsp;文字<br>第二段 &lt;tag&gt;</div>
<a class="next" href="/chapter/1_2">下一页</a>
''';

const _chapter1Page2 = '''
<div id="content">第二页正文</div>
''';

const _chapterSubHtml = '''
<div id="content">正文广告内容</div>
<div id="sub">副文内容</div>
''';

const _detailHtml = '''
<div id="info">
  <h1 class="name">斗破苍穹 作者：天蚕土豆</h1>
  <span class="author">作者：天蚕土豆</span>
  <span class="kind">玄幻</span>
  <span class="words">530万</span>
  <a class="latest">第一章 陨落的天才</a>
  <div class="intro"><p>这里是简介</p><p>第二段简介</p></div>
  <img class="cover" src="/cover/detail.jpg">
  <a class="toc" href="/toc/1">目录</a>
  <span class="update">2024-05-01</span>
</div>
''';

const _searchHtml = '''
<div class="list">
  <div class="item">
    <a class="link" href="/book/1"><img class="cover" src="/cover/1.jpg"><span class="name">斗破苍穹 作者：天蚕土豆</span></a>
    <span class="author">作者：天蚕土豆</span>
    <span class="kind">玄幻</span>
    <span class="words">123456</span>
    <span class="latest">第一章 陨落的天才</span>
    <span class="intro">这里是简介</span>
    <span class="time">2024-01-01</span>
  </div>
  <div class="item">
    <a class="link" href="/book/2"><img class="cover" src="/cover/2.jpg"><span class="name">完美世界 辰东 著</span></a>
    <span class="author">辰东 著</span>
    <span class="kind">仙侠</span>
    <span class="words">50000</span>
    <span class="latest">第二章 新的开始</span>
    <span class="intro">简介二</span>
    <span class="time">2024-02-02</span>
  </div>
  <div class="item">
    <a class="link" href="/book/1"><img class="cover" src="/cover/1.jpg"><span class="name">重复的书</span></a>
    <span class="author">作者：重复</span>
    <span class="kind">玄幻</span>
  </div>
</div>
''';

const _tocDebug = '''
<ul class="chapters">
  <div class="chapter"><span class="name">第一章 陨落</span><a href="/chapter/1"></a></div>
  <div class="chapter"><span class="name">第二章 突破</span><a href="/chapter/2"></a></div>
</ul>
''';

const _tocPage1 = '''
<ul class="chapters">
  <div class="chapter"><span class="name">第一卷 少年</span><span class="volume">1</span></div>
  <div class="chapter"><span class="name">第一章 陨落</span><a href="/chapter/1"></a></div>
  <div class="chapter"><span class="name">第二章 突破</span><a href="/chapter/2,{&quot;webView&quot;:true}"></a></div>
</ul>
<a class="next" href="/toc/2">下一页</a>
''';

const _tocPage2 = '''
<ul class="chapters">
  <div class="chapter"><span class="name">第三章 高潮</span><a href="/chapter/3"></a></div>
  <div class="chapter"><span class="name">第四章 尾声</span><a href="/chapter/4"></a></div>
</ul>
''';
