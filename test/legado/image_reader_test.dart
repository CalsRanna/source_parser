import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:source_parser/component/reader/reader_controller.dart';
import 'package:source_parser/component/reader/reader_delegate.dart';
import 'package:source_parser/legado/legado_source_engine.dart';
import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/legado/net/legado_http_client.dart';
import 'package:source_parser/page/reader/image_reader_view.dart';
import 'package:source_parser/widget/book_cover.dart';

import 'corpus/replay_harness.dart';

class _FakeImageDelegate extends ReaderDelegate {
  final List<String> names;
  final Map<int, List<ReaderImage>> images;
  final Uint8List imageBytes;
  bool failImages = false;
  bool failBytes = false;
  int fetchImagesCalls = 0;
  int fetchBytesCalls = 0;
  int saveProgressCalls = 0;
  int lastSavedChapter = -1;

  _FakeImageDelegate({
    required this.names,
    required this.images,
    required this.imageBytes,
  });

  @override
  int get totalChapterCount => names.length;

  @override
  bool get supportsImageReading => true;

  @override
  Future<String> fetchContent(int chapterIndex,
      {bool reacquire = false}) async {
    return '文本内容';
  }

  @override
  Future<List<ReaderImage>> fetchImages(
    int chapterIndex, {
    bool reacquire = false,
  }) async {
    fetchImagesCalls++;
    if (failImages) throw StateError('章节加载失败');
    return images[chapterIndex] ?? const [];
  }

  @override
  Future<Uint8List> fetchImageBytes(
    int chapterIndex,
    ReaderImage image, {
    bool reacquire = false,
  }) async {
    fetchBytesCalls++;
    if (failBytes) throw StateError('图片加载失败');
    return imageBytes;
  }

  @override
  String getChapterName(int index) => names[index];

  @override
  Future<ReaderInitialState> loadInitialState() async {
    return ReaderInitialState(
      bookName: '测试漫画',
      totalChapterCount: names.length,
      initialChapterIndex: 0,
      initialPageIndex: 0,
    );
  }

  @override
  Future<void> onLeave() async {}

  @override
  Future<void> saveProgress({
    required int chapterIndex,
    required int pageIndex,
  }) async {
    saveProgressCalls++;
    lastSavedChapter = chapterIndex;
  }
}

void main() {
  final pngBytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  );

  group('ReaderController 图片阅读模式', () {
    test('加载图片章节并支持切换章节、刷新与图片缓存', () async {
      final delegate = _FakeImageDelegate(
        names: const ['第1话', '第2话'],
        images: {
          0: const [
            ReaderImage(url: 'https://img.example/1/1.png'),
            ReaderImage(url: 'https://img.example/1/2.png'),
          ],
          1: const [ReaderImage(url: 'https://img.example/2/1.png')],
        },
        imageBytes: Uint8List.fromList(pngBytes),
      );
      final controller = ReaderController(
        delegate: delegate,
        initialPageIndex: 0,
        progressDebounceDuration: Duration.zero,
      );

      await controller.loadCurrentChapter();
      expect(controller.isImageMode.value, isTrue);
      expect(
        controller.currentChapterImages.value.map((image) => image.url),
        ['https://img.example/1/1.png', 'https://img.example/1/2.png'],
      );
      expect(controller.imageError.value, isEmpty);
      expect(controller.imageLoading.value, isFalse);
      expect(delegate.fetchImagesCalls, 1);

      final first = controller.currentChapterImages.value.first;
      final bytes1 = await controller.loadImageBytes(first);
      final bytes2 = await controller.loadImageBytes(first);
      expect(bytes1, same(bytes2));
      expect(delegate.fetchBytesCalls, 1);

      controller.invalidateImage(first);
      await controller.loadImageBytes(first);
      expect(delegate.fetchBytesCalls, 2);

      controller.nextChapter();
      await Future<void>.delayed(Duration.zero);
      expect(controller.chapterIndex.value, 1);
      expect(
        controller.currentChapterImages.value.map((image) => image.url),
        ['https://img.example/2/1.png'],
      );
      expect(delegate.fetchImagesCalls, 2);

      controller.previousChapter();
      await Future<void>.delayed(Duration.zero);
      expect(controller.chapterIndex.value, 0);
      expect(
        controller.currentChapterImages.value.map((image) => image.url),
        ['https://img.example/1/1.png', 'https://img.example/1/2.png'],
      );
      expect(delegate.fetchImagesCalls, 3);

      await controller.reloadImages();
      expect(delegate.fetchImagesCalls, 4);
      await Future<void>.delayed(Duration.zero);
      expect(delegate.saveProgressCalls, greaterThan(0));
      expect(delegate.lastSavedChapter, 0);
    });

    test('章节图片解析失败后可重试恢复', () async {
      final delegate = _FakeImageDelegate(
        names: const ['第1话'],
        images: {
          0: const [ReaderImage(url: 'https://img.example/1.png')],
        },
        imageBytes: Uint8List.fromList(pngBytes),
      )..failImages = true;
      final controller = ReaderController(
        delegate: delegate,
        initialPageIndex: 0,
        progressDebounceDuration: Duration.zero,
      );

      await controller.loadCurrentChapter();
      expect(controller.isImageMode.value, isTrue);
      expect(controller.currentChapterImages.value, isEmpty);
      expect(controller.imageError.value, contains('章节加载失败'));
      expect(controller.imageLoading.value, isFalse);

      delegate.failImages = false;
      await controller.reloadImages();
      expect(controller.imageError.value, isEmpty);
      expect(controller.currentChapterImages.value, hasLength(1));
      await Future<void>.delayed(Duration.zero);
    });
  });

  testWidgets('ImageReaderView 渲染图片并在加载失败后重试', (tester) async {
    final delegate = _FakeImageDelegate(
      names: const ['第1话'],
      images: {
        0: const [ReaderImage(url: 'https://img.example/1.png')],
      },
      imageBytes: Uint8List.fromList(pngBytes),
    )..failBytes = true;
    final controller = ReaderController(
      delegate: delegate,
      initialPageIndex: 0,
      progressDebounceDuration: Duration.zero,
    );
    controller.isImageMode.value = true;
    controller.currentChapterImages.value = const [
      ReaderImage(url: 'https://img.example/1.png'),
    ];

    await tester.pumpWidget(
      MaterialApp(
          home: Scaffold(body: ImageReaderView(controller: controller))),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('加载失败'), findsOneWidget);

    delegate.failBytes = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    final renderedImage = find.byWidgetPredicate(
      (widget) => widget.runtimeType.toString() == 'Image',
      skipOffstage: false,
    );
    expect(renderedImage, findsOneWidget);
    expect(delegate.fetchBytesCalls, greaterThanOrEqualTo(2));

    await tester.tap(find.byType(ImageReaderView));
    await tester.pump();
    expect(controller.showOverlay.value, isTrue);
  });

  testWidgets('BookCover 使用 coverDecodeJs 解码后的字节显示封面', (tester) async {
    final engine = LegadoSourceEngine.instance;
    final tempDir = Directory.systemTemp.createTempSync('book_cover_widget_');
    engine.configureStorage(tempDir);
    final adapter = ReplayHttpAdapter([
      ReplayRoute(
        path: '/cover.png',
        bytes: pngBytes,
        headers: const {
          'content-type': ['image/png'],
        },
      ),
    ]);
    final dio = Dio(
      BaseOptions(
        responseType: ResponseType.bytes,
        validateStatus: (_) => true,
      ),
    );
    dio.httpClientAdapter = adapter;
    engine.httpClient = LegadoHttpClient(
      dio: dio,
      cookieStore: engine.cookieStore,
      cacheDuration: Duration.zero,
    );
    addTearDown(() {
      engine.httpClient = null;
      engine.resetCoverState();
      engine.clearChapterImageCache();
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    final source = LegadoBookSource(
      bookSourceUrl: 'https://img.example',
      coverDecodeJs: r'''(function(){
  var out = new Packages.java.io.ByteArrayOutputStream();
  var b;
  while ((b = result.read()) != -1) { out.write(b); }
  return out.toByteArray();
})()''',
    );
    engine.registerCoverSource('https://img.example/cover.png', source);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BookCover(url: 'https://img.example/cover.png'),
        ),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    final memoryImages = find.byWidgetPredicate(
      (widget) => widget is Image && widget.image is MemoryImage,
    );
    expect(memoryImages, findsOneWidget);
    expect(adapter.unmatched, isEmpty);
  });
}
