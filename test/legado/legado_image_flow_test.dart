import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:source_parser/legado/flow/legado_flow_runner.dart';
import 'package:source_parser/legado/flow/legado_image.dart';
import 'package:source_parser/legado/legado_source_engine.dart';
import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/legado/net/legado_http_client.dart';
import 'package:source_parser/legado/net/legado_rate_limiter.dart';
import 'package:source_parser/model/book_entity.dart';
import 'package:source_parser/model/chapter_entity.dart';
import 'package:source_parser/model/source_entity.dart';
import 'package:source_parser/page/reader/local_reader_delegate.dart';

import 'corpus/replay_harness.dart';
import 'quickjs_test_helper.dart';

void main() {
  setUpAll(ensureQuickJsLibrary);

  final engine = LegadoSourceEngine.instance;
  final pngBytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  );

  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('legado_image_');
    engine.configureStorage(tempDir);
  });

  tearDown(() {
    engine.httpClient = null;
    engine.resetCoverState();
    engine.clearChapterImageCache();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  ReplayHttpAdapter useReplayClient(List<ReplayRoute> routes) {
    final adapter = ReplayHttpAdapter(routes);
    final dio = Dio(
      BaseOptions(
        responseType: ResponseType.bytes,
        validateStatus: (_) => true,
      ),
    );
    dio.httpClientAdapter = adapter;
    var virtualNow = DateTime(2026, 1, 1);
    final rateLimiter = LegadoRequestRateLimiter(
      now: () => virtualNow,
      delay: (duration) async {
        virtualNow = virtualNow.add(duration);
      },
    );
    engine.httpClient = LegadoHttpClient(
      dio: dio,
      cookieStore: engine.cookieStore,
      cacheDuration: Duration.zero,
      rateLimiter: rateLimiter,
    );
    return adapter;
  }

  group('LegadoImageExtractor', () {
    test('解析带请求选项与 style 的 img 标签并去重', () {
      const html = '<img src="https://img.example/1.jpg,'
          '{"headers":{"Referer":"https://ref.example/"}}" '
          'style="width:100%;height:auto;">\n'
          '<img data-src="/pics/2.png">\n'
          '<amp-img src="https://img.example/1.jpg,'
          '{"headers":{"Referer":"https://ref.example/"}}"></amp-img>';
      final images = LegadoImageExtractor.extract(
        html,
        baseUrl: 'https://book.example/chapter/1',
      );
      expect(
        images.map((entry) => entry.url).toList(),
        [
          'https://img.example/1.jpg',
          'https://book.example/pics/2.png',
        ],
      );
      expect(
        images.first.options,
        ',{"headers":{"Referer":"https://ref.example/"}}',
      );
      expect(
        images.first.requestUrl,
        'https://img.example/1.jpg,'
        '{"headers":{"Referer":"https://ref.example/"}}',
      );
      expect(images.last.options, isEmpty);
    });

    test('解析纯地址行、JSON 数组与 data:image', () {
      final plain = LegadoImageExtractor.extract(
        'https://img.example/1.jpg,{"headers":{"Referer":"https://r/"}}\n'
        '/images/2.webp',
        baseUrl: 'https://site.example/read/1',
      );
      expect(
        plain.map((entry) => entry.url).toList(),
        ['https://img.example/1.jpg', 'https://site.example/images/2.webp'],
      );
      expect(plain.first.options, contains('Referer'));

      final json = LegadoImageExtractor.extract(
        '[{"url":"https://img.example/3.png"},{"src":"/4.jpg"}]',
        baseUrl: 'https://site.example/',
      );
      expect(
        json.map((entry) => entry.url).toList(),
        ['https://img.example/3.png', 'https://site.example/4.jpg'],
      );

      final dataUri = LegadoImageExtractor.extract(
        '<img src="data:image/png;base64,AAAA">',
      );
      expect(dataUri.single.url, 'data:image/png;base64,AAAA');
      expect(
        LegadoImageExtractor.extract('<img src="javascript:void(0)">'),
        isEmpty,
      );
    });
  });

  test('159 包子漫画夹具解析章节图片列表', () async {
    final bundle = ReplayBundle.fromFile(
      'test/legado/corpus/replay/159_baozimh_image_source.json',
    );
    final adapter = useReplayClient(bundle.routes);
    final runner = LegadoFlowRunner(
      engine: engine,
      source: bundle.toBookSource(),
      sourceId: bundle.sourceIndex,
    );
    final images = await runner.getChapterImages(
      url: 'https://www.baozimh.com/comic/chapter/test_comic/1',
      title: '第1话',
      bookUrl: 'https://www.baozimh.com/comic/test_comic',
    );
    expect(
      images.map((entry) => entry.url).toList(),
      [
        'https://img.example/159/1.jpg',
        'https://img.example/159/2.jpg',
      ],
    );
    expect(images.first.options, contains('Referer'));
    expect(images.first.options, contains('https://www.baozimh.com/'));
    expect(adapter.unmatched, isEmpty);
  });

  test('loadContentImage 应用图片请求选项并执行 imageDecode 与缓存', () async {
    final adapter = useReplayClient([
      ReplayRoute(
        path: '/img/1.png',
        bytes: pngBytes,
        headers: const {
          'content-type': ['image/png'],
        },
      ),
    ]);
    final source = LegadoBookSource(
      bookSourceUrl: 'https://img.example',
      ruleContent: LegadoContentRule({
        'imageDecode': '(function(){ return result.slice(0, 8); })()',
      }),
    );
    const requestUrl = 'https://img.example/img/1.png,'
        '{"headers":{"Referer":"https://ref.example/chapter"}}';
    final bytes = await engine.loadContentImage(
      source,
      requestUrl,
      baseUrl: 'https://img.example/chapter/1',
    );
    expect(bytes, pngBytes.sublist(0, 8));
    expect(adapter.requests.length, 1);
    expect(adapter.requests.last.path, '/img/1.png');
    expect(
      adapter.requests.last.headers['referer'],
      'https://ref.example/chapter',
    );

    await engine.loadContentImage(
      source,
      requestUrl,
      baseUrl: 'https://img.example/chapter/1',
    );
    expect(adapter.requests.length, 1, reason: '命中内存缓存不应重复下载');

    await engine.loadContentImage(
      source,
      requestUrl,
      baseUrl: 'https://img.example/chapter/1',
      reacquire: true,
    );
    expect(adapter.requests.length, 2);
    expect(adapter.unmatched, isEmpty);
  });

  test('图片章节合并 nextContentUrl 并去重', () async {
    final adapter = useReplayClient([
      ReplayRoute(
        path: '/imgchap/1',
        bytes: utf8.encode(
          '<div id="content"><img src="/a.png"><img src="/b.png"></div>'
          '<a id="next" href="/imgchap/2">下一页</a>',
        ),
        headers: const {
          'content-type': ['text/html; charset=utf-8'],
        },
      ),
      ReplayRoute(
        path: '/imgchap/2',
        bytes: utf8.encode(
          '<div id="content"><img src="/b.png"><img src="/c.png"></div>',
        ),
        headers: const {
          'content-type': ['text/html; charset=utf-8'],
        },
      ),
    ]);
    final runner = LegadoFlowRunner(
      engine: engine,
      source: LegadoBookSource(
        bookSourceUrl: 'https://img.example',
        bookSourceType: 2,
        ruleContent: LegadoContentRule({
          'content': 'id.content@html',
          'nextContentUrl': 'id.next@href',
        }),
      ),
    );
    final images = await runner.getChapterImages(
      url: 'https://img.example/imgchap/1',
      title: '第1话',
    );
    expect(
      images.map((entry) => entry.url).toList(),
      [
        'https://img.example/a.png',
        'https://img.example/b.png',
        'https://img.example/c.png',
      ],
    );
    expect(adapter.unmatched, isEmpty);
  });

  test('LocalReaderDelegate 文本 Legado 正文走引擎解析', () async {
    final adapter = useReplayClient([
      ReplayRoute(
        path: '/chapter/text',
        bytes: utf8.encode('<div id="content"><p>正文内容</p></div>'),
        headers: const {
          'content-type': ['text/html; charset=utf-8'],
        },
      ),
    ]);
    final sourceJson = <String, dynamic>{
      'bookSourceUrl': 'https://txt.example',
      'bookSourceName': '文本测试源',
      'ruleContent': <String, dynamic>{
        'content': 'id.content@text',
      },
    };
    final sourceEntity = SourceEntity()
      ..id = 2
      ..name = '文本测试源'
      ..url = 'https://txt.example'
      ..engine = 'legado'
      ..rawSource = jsonEncode(sourceJson);
    final delegate = LocalReaderDelegate(
      book: BookEntity()
        ..id = 2
        ..name = '测试小说'
        ..sourceId = 2,
    )
      ..source = sourceEntity
      ..chapters = [
        ChapterEntity()
          ..id = 1
          ..name = '第1话'
          ..url = 'https://txt.example/chapter/text',
      ];

    expect(delegate.supportsImageReading, isFalse);
    final content = await delegate.fetchContent(0);
    expect(content, contains('第1话'));
    expect(content, contains('正文内容'));
    expect(adapter.unmatched, isEmpty);
  });

  test('LocalReaderDelegate 图片书源链路返回图片列表并解码字节', () async {
    final adapter = useReplayClient([
      ReplayRoute(
        path: '/chapter/1',
        bytes: utf8.encode(
          '<div id="content">'
          '<img src="/img/1.png,'
          '{"headers":{"Referer":"https://ref.example/chapter"}}">'
          '</div>',
        ),
        headers: const {
          'content-type': ['text/html; charset=utf-8'],
        },
      ),
      ReplayRoute(
        path: '/img/1.png',
        bytes: pngBytes,
        headers: const {
          'content-type': ['image/png'],
        },
      ),
    ]);
    final sourceJson = <String, dynamic>{
      'bookSourceUrl': 'https://img.example',
      'bookSourceName': '图片测试源',
      'bookSourceType': 2,
      'ruleContent': <String, dynamic>{
        'content':
            r'''<js>(function(){ return '<img src="https://img.example/img/1.png,{"headers":{"Referer":"https://ref.example/chapter"}}">'; })()</js>''',
        'imageDecode': '(function(){ return result.slice(0, 8); })()',
      },
    };
    final sourceEntity = SourceEntity()
      ..id = 1
      ..name = '图片测试源'
      ..url = 'https://img.example'
      ..type = 'image'
      ..engine = 'legado'
      ..rawSource = jsonEncode(sourceJson);
    final delegate = LocalReaderDelegate(
      book: BookEntity()
        ..id = 1
        ..name = '测试漫画'
        ..sourceId = 1,
    )
      ..source = sourceEntity
      ..chapters = [
        ChapterEntity()
          ..id = 1
          ..name = '第1话'
          ..url = 'https://img.example/chapter/1',
      ];

    expect(delegate.supportsImageReading, isTrue);
    final images = await delegate.fetchImages(0);
    expect(images.length, 1);
    expect(images.first.url, 'https://img.example/img/1.png');
    expect(images.first.requestUrl, contains('Referer'));

    final bytes = await delegate.fetchImageBytes(0, images.first);
    expect(bytes, pngBytes.sublist(0, 8));
    final imageRequest =
        adapter.requests.firstWhere((request) => request.path == '/img/1.png');
    expect(
      imageRequest.headers['referer'],
      'https://ref.example/chapter',
    );
    expect(adapter.unmatched, isEmpty);
  });
}
