import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/model/available_source_entity.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/chapter_entity.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/page/reader/local_reader_delegate.dart';
import 'package:wick/page/reader/reader_view_model.dart';
import 'package:wick/router/router.dart';
import 'package:wick/util/cache_network.dart';
import 'package:wick/util/chapter_cache.dart';
import 'package:wick/view_model/app_theme_view_model.dart';
import 'package:wick/view_model/source_parser_view_model.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';
import 'package:wick_engine/legado/net/legado_http_client.dart';
import 'package:wick_engine/legado/net/legado_rate_limiter.dart';

import 'corpus/replay_harness.dart';
import 'quickjs_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureQuickJsLibrary);

  final engine = LegadoSourceEngine.instance;
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('reader_cache_');
    engine.configureStorage(tempDir);
    SharedPreferences.setMockInitialValues({});
    await GetIt.instance.reset();
    GetIt.instance.registerSingleton<SourceParserViewModel>(
      SourceParserViewModel()..screenSize.value = const Size(400, 800),
    );
    GetIt.instance.registerSingleton<AppThemeViewModel>(_FakeThemeViewModel());
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async {
            if (call.method.contains('Cache') ||
                call.method.contains('Directory')) {
              return tempDir.path;
            }
            return tempDir.path;
          },
        );
  });

  tearDown(() async {
    engine.httpClient = null;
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

  LocalReaderDelegate buildDelegate({BookEntity? book}) {
    return LocalReaderDelegate(
        book:
            book ??
            (BookEntity()
              ..id = 7
              ..name = '缓存测试书'
              ..sourceId = 1),
      )
      ..source = legadoSourceEntity(
        id: 1,
        url: 'https://txt.example',
        name: '文本测试源',
      )
      ..chapters = [
        ChapterEntity()
          ..id = 1
          ..name = '第1章'
          ..url = 'https://txt.example/chapter/1'
          ..bookId = 7,
        ChapterEntity()
          ..id = 2
          ..name = '第2章'
          ..url = 'https://txt.example/chapter/2'
          ..bookId = 7,
      ];
  }

  group('Legado 书源离线缓存', () {
    test('预缓存后断网可离线阅读，且阅读时命中缓存不再请求网络', () async {
      final adapter = useReplayClient([
        ReplayRoute(
          path: '/chapter/1',
          bytes: utf8.encode('<div id="content">第一章正文</div>'),
          headers: const {
            'content-type': ['text/html; charset=utf-8'],
          },
        ),
        ReplayRoute(
          path: '/chapter/2',
          bytes: utf8.encode('<div id="content">第二章正文</div>'),
          headers: const {
            'content-type': ['text/html; charset=utf-8'],
          },
        ),
      ]);
      final delegate = buildDelegate();

      await delegate.precacheChapter(0);
      expect(adapter.requests.length, 1);
      expect(await delegate.isChapterCached(0), isTrue);
      expect(await delegate.isChapterCached(1), isFalse);

      // 断网：任何请求都会 404。
      engine.httpClient = LegadoHttpClient(
        dio: Dio(BaseOptions(validateStatus: (_) => true))
          ..httpClientAdapter = ReplayHttpAdapter(const []),
        cacheDuration: Duration.zero,
      );
      final content = await delegate.fetchContent(0);
      expect(content, contains('第1章'));
      expect(content, contains('第一章正文'));

      // 再次预缓存已缓存的章节不会重新请求。
      await delegate.precacheChapter(0);
      engine.httpClient = LegadoHttpClient(
        dio: Dio(BaseOptions(validateStatus: (_) => true))
          ..httpClientAdapter = adapter,
        cacheDuration: Duration.zero,
      );
      final before = adapter.requests.length;
      await delegate.precacheChapter(0);
      expect(adapter.requests.length, before);
    });

    test('阅读时自动写入缓存，强制刷新（reacquire）忽略缓存重新抓取', () async {
      final adapter = useReplayClient([
        ReplayRoute(
          path: '/chapter/1',
          bytes: utf8.encode('<div id="content">旧正文</div>'),
          headers: const {
            'content-type': ['text/html; charset=utf-8'],
          },
        ),
      ]);
      final delegate = buildDelegate();

      final first = await delegate.fetchContent(0);
      expect(first, contains('旧正文'));
      expect(adapter.requests.length, 1);
      expect(await delegate.isChapterCached(0), isTrue);

      final cached = await delegate.fetchContent(0);
      expect(cached, contains('旧正文'));
      expect(adapter.requests.length, 1);

      final refreshed = await delegate.fetchContent(0, reacquire: true);
      expect(adapter.requests.length, 2);
      expect(refreshed, contains('旧正文'));

      final network = ChapterCache.network('缓存测试书');
      final cacheFile = await network.read(
        ChapterCache.contentKey('https://txt.example/chapter/1'),
      );
      expect(cacheFile, '旧正文');
    });

    test('目录缓存标记读取正文缓存', () async {
      useReplayClient([
        ReplayRoute(
          path: '/chapter/1',
          bytes: utf8.encode('<div id="content">正文</div>'),
          headers: const {
            'content-type': ['text/html; charset=utf-8'],
          },
        ),
      ]);
      final delegate = buildDelegate();
      expect(await delegate.isChapterCached(0), isFalse);
      await delegate.precacheChapter(0);
      expect(await delegate.isChapterCached(0), isTrue);
    });

    test('清除书籍缓存会同时清除正文缓存', () async {
      useReplayClient([
        ReplayRoute(
          path: '/chapter/1',
          bytes: utf8.encode('<div id="content">正文</div>'),
          headers: const {
            'content-type': ['text/html; charset=utf-8'],
          },
        ),
      ]);
      final delegate = buildDelegate();
      await delegate.precacheChapter(0);
      expect(await delegate.isChapterCached(0), isTrue);

      await CacheManager(prefix: '缓存测试书').clearCache();
      expect(await delegate.isChapterCached(0), isFalse);
    });
  });

  group('阅读器换源', () {
    ReaderViewModel buildViewModel() {
      final book = BookEntity()
        ..id = 7
        ..name = '换源测试书'
        ..sourceId = 1
        ..catalogueUrl = 'https://old.example/toc'
        ..url = 'https://old.example/book';
      final viewModel = ReaderViewModel(book: book);
      viewModel.delegate
        ..source = legadoSourceEntity(
          id: 1,
          url: 'https://old.example',
          name: '旧书源',
        )
        ..catalogueUrl = book.catalogueUrl
        ..chapters = [
          ChapterEntity()
            ..id = 1
            ..name = '旧第1章'
            ..url = 'https://old.example/chapter/1'
            ..bookId = 7,
          ChapterEntity()
            ..id = 2
            ..name = '旧第2章'
            ..url = 'https://old.example/chapter/2'
            ..bookId = 7,
        ];
      return viewModel;
    }

    Future<void> cacheOldChapter() async {
      final network = ChapterCache.network('换源测试书');
      for (final index in [0, 1]) {
        await network.cache(
          ChapterCache.contentKey('https://old.example/chapter/${index + 1}'),
          '旧正文$index',
        );
      }
    }

    testWidgets('换源失败时关闭加载框并保留原书源与章节', (tester) async {
      final viewModel = buildViewModel();
      final oldSource = viewModel.delegate.source;
      final oldChapters = viewModel.delegate.chapters;
      final oldCatalogueUrl = viewModel.delegate.catalogueUrl;

      // 让 DialogUtil 的全局 navigatorKey 可用。
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: globalKey,
          home: const Scaffold(body: SizedBox()),
        ),
      );

      await tester.runAsync(cacheOldChapter);
      viewModel.controller.isRotating = true;
      final error = await tester.runAsync(
        () => viewModel.switchSource(
          AvailableSourceEntity()
            ..sourceId = 2
            ..url = 'https://new.example/book'
            ..name = '新书源'
            ..bookId = 7,
          catalogueUrlLoader: (_) async => 'https://new.example/toc',
          chaptersLoader: () async => throw StateError('网络错误'),
          sourceLoader: (_) async => legadoSourceEntity(
            id: 2,
            url: 'https://new.example',
            name: '新书源',
          ),
        ),
      );
      await tester.pump();

      expect(error, StringConfig.switchSourceFailed);
      expect(viewModel.delegate.source, same(oldSource));
      expect(viewModel.delegate.catalogueUrl, oldCatalogueUrl);
      expect(viewModel.delegate.chapters, same(oldChapters));
      expect(viewModel.controller.isRotating, isFalse);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(viewModel.book.sourceId, 1);
    });

    testWidgets('换源返回空章节时恢复状态并提示没有找到章节', (tester) async {
      final viewModel = buildViewModel();
      final oldSource = viewModel.delegate.source;
      final oldChapters = viewModel.delegate.chapters;

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: globalKey,
          home: const Scaffold(body: SizedBox()),
        ),
      );

      await tester.runAsync(cacheOldChapter);
      final error = await tester.runAsync(
        () => viewModel.switchSource(
          AvailableSourceEntity()
            ..sourceId = 2
            ..url = 'https://new.example/book'
            ..name = '新书源'
            ..bookId = 7,
          catalogueUrlLoader: (_) async => 'https://new.example/toc',
          chaptersLoader: () async => [],
          sourceLoader: (_) async => legadoSourceEntity(
            id: 2,
            url: 'https://new.example',
            name: '新书源',
          ),
        ),
      );
      await tester.pump();

      expect(error, StringConfig.chapterNotFound);
      expect(viewModel.delegate.source, same(oldSource));
      expect(viewModel.delegate.chapters, same(oldChapters));
      expect(viewModel.controller.isRotating, isFalse);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(viewModel.book.sourceId, 1);
    });
  });
}

SourceEntity legadoSourceEntity({
  required int id,
  required String url,
  required String name,
}) {
  return SourceEntity()
    ..id = id
    ..name = name
    ..url = url
    ..rawSource = jsonEncode(legadoSourceJson(url, name));
}

Map<String, Object?> legadoSourceJson(String url, String name) {
  return {
    'bookSourceUrl': url,
    'bookSourceName': name,
    'ruleContent': {'content': 'id.content@text'},
  };
}

class _FakeThemeViewModel extends AppThemeViewModel {
  @override
  Future<void> initSignals() async {}
}
