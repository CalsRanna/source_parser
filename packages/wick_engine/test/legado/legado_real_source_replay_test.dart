import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wick_engine/legado/flow/legado_flow_runner.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';
import 'package:wick_engine/legado/net/legado_http_client.dart';
import 'package:wick_engine/legado/net/legado_rate_limiter.dart';

import 'corpus/replay_harness.dart';
import 'quickjs_test_helper.dart';

void main() {
  setUpAll(ensureQuickJsLibrary);

  final engine = LegadoSourceEngine.instance;
  final fixtureDir = Directory('test/legado/corpus/replay');
  final files =
      fixtureDir
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  test('真实书源回放夹具数量不少于 12 个', () {
    expect(files.length, greaterThanOrEqualTo(12));
  });

  for (final file in files) {
    final bundle = ReplayBundle.fromFile(file.path);
    test('真实书源离线回放：${bundle.name}', () async {
      final tempDir = Directory.systemTemp.createTempSync('legado_replay_');
      try {
        engine.configureStorage(tempDir);
        final adapter = ReplayHttpAdapter(bundle.routes);
        final dio = Dio(
          BaseOptions(
            responseType: ResponseType.bytes,
            validateStatus: (_) => true,
          ),
        );
        dio.httpClientAdapter = adapter;
        // 离线回放使用虚拟时钟模拟 concurrentRate，避免真实等待拖慢测试。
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
        final source = bundle.toBookSource();
        final runner = LegadoFlowRunner(
          engine: engine,
          source: source,
          sourceId: bundle.sourceIndex,
        );
        final exp = bundle.expect;

        String? stringValue(String key) => exp[key]?.toString();

        // ------------------------------------------------------------ 搜索
        final keyword = stringValue('keyword');
        if (keyword != null) {
          final books = await runner.search(keyword, page: 1);
          expect(books, isNotEmpty, reason: '搜索没有返回结果');
          final first = books.first;
          final searchName = stringValue('searchName');
          if (searchName != null) {
            expect(first.name, searchName, reason: '搜索书名');
          }
          final searchNameContains = stringValue('searchNameContains');
          if (searchNameContains != null) {
            expect(first.name, contains(searchNameContains), reason: '搜索书名包含');
          }
          final searchAuthor = stringValue('searchAuthor');
          if (searchAuthor != null) {
            expect(first.author, searchAuthor, reason: '搜索作者');
          }
          final searchBookUrl = stringValue('searchBookUrl');
          if (searchBookUrl != null) {
            expect(first.url, searchBookUrl, reason: '搜索书籍地址');
          }
          final searchCategoryContains = stringValue('searchCategoryContains');
          if (searchCategoryContains != null) {
            expect(first.category, contains(searchCategoryContains));
          }
          final searchCategory = stringValue('searchCategory');
          if (searchCategory != null) {
            expect(first.category, searchCategory);
          }
          final searchLastChapter = stringValue('searchLastChapter');
          if (searchLastChapter != null) {
            expect(first.latestChapter, searchLastChapter);
          }
          final searchCover = stringValue('searchCover');
          if (searchCover != null) {
            expect(first.cover, searchCover);
          }
        }

        // ------------------------------------------------------------ 发现
        if (source.exploreUrl.trim().isNotEmpty) {
          final results = await runner.explore(page: 1);
          final exploreTitle = stringValue('exploreTitle');
          if (exploreTitle != null) {
            final result = results.firstWhere(
              (item) => item.title == exploreTitle,
              orElse: () => throw TestFailure(
                '未找到发现分类 "$exploreTitle"，实际: ${results.map((e) => e.title).toList()}',
              ),
            );
            expect(result.books, isNotEmpty, reason: '发现分类 $exploreTitle 无书籍');
            final firstBook = result.books.first;
            final exploreFirstName = stringValue('exploreFirstName');
            if (exploreFirstName != null) {
              expect(firstBook.name, exploreFirstName, reason: '发现首本书名');
            }
            final exploreFirstNameContains = stringValue(
              'exploreFirstNameContains',
            );
            if (exploreFirstNameContains != null) {
              expect(firstBook.name, contains(exploreFirstNameContains));
            }
            final exploreFirstAuthor = stringValue('exploreFirstAuthor');
            if (exploreFirstAuthor != null) {
              expect(firstBook.author, exploreFirstAuthor);
            }
            final exploreFirstUrl = stringValue('exploreFirstUrl');
            if (exploreFirstUrl != null) {
              expect(firstBook.url, exploreFirstUrl);
            }
          }
        }

        // ------------------------------------------------------------ 详情/目录/正文
        final bookUrl = stringValue('bookUrl');
        if (bookUrl != null) {
          final book = await runner.getBookInfo(bookUrl);
          final detailName = stringValue('detailName');
          if (detailName != null) {
            expect(book.name, detailName, reason: '详情书名');
          }
          final detailNameContains = stringValue('detailNameContains');
          if (detailNameContains != null) {
            expect(book.name, contains(detailNameContains));
          }
          final detailAuthor = stringValue('detailAuthor');
          if (detailAuthor != null) {
            expect(book.author, detailAuthor, reason: '详情作者');
          }
          final detailCategory = stringValue('detailCategory');
          if (detailCategory != null) {
            expect(book.category, detailCategory, reason: '详情分类');
          }
          final detailCategoryContains = stringValue('detailCategoryContains');
          if (detailCategoryContains != null) {
            expect(book.category, contains(detailCategoryContains));
          }
          final detailLatestChapter = stringValue('detailLatestChapter');
          if (detailLatestChapter != null) {
            expect(book.latestChapter, detailLatestChapter, reason: '最新章节');
          }
          final detailCover = stringValue('detailCover');
          if (detailCover != null) {
            expect(book.cover, detailCover, reason: '详情封面');
          }
          final detailWords = stringValue('detailWords');
          if (detailWords != null) {
            expect(book.words, detailWords, reason: '详情字数');
          }
          final expectedCatalogueUrl = stringValue('detailCatalogueUrl');
          if (expectedCatalogueUrl != null) {
            expect(book.catalogueUrl, expectedCatalogueUrl, reason: '目录地址');
          }

          final tocUrl =
              expectedCatalogueUrl ??
              (book.catalogueUrl.isNotEmpty ? book.catalogueUrl : bookUrl);
          final chapters = await runner.getChapters(tocUrl, bookUrl: bookUrl);
          expect(chapters, isNotEmpty, reason: '目录为空');
          final expectedTocNames = exp['tocNames'];
          if (expectedTocNames is List) {
            expect(
              chapters.map((chapter) => chapter.name).toList(),
              expectedTocNames.map((item) => item.toString()).toList(),
              reason: '目录章节名',
            );
          }
          for (final chapter in chapters) {
            expect(chapter.url, isNotEmpty, reason: '章节地址为空');
          }
          final content = await runner.getContent(
            url: chapters.first.url,
            title: chapters.first.name,
            bookUrl: bookUrl,
          );
          final contentContains = exp['contentContains'];
          if (contentContains is List) {
            for (final needle in contentContains) {
              expect(
                content,
                contains(needle.toString()),
                reason: '正文应包含 $needle，实际: $content',
              );
            }
          }
          final contentNotContains = exp['contentNotContains'];
          if (contentNotContains is List) {
            for (final needle in contentNotContains) {
              expect(
                content,
                isNot(contains(needle.toString())),
                reason: '正文不应包含 $needle，实际: $content',
              );
            }
          }
        }

        // ------------------------------------------------------------ 请求断言
        final expectedRequests = exp['requests'];
        if (expectedRequests is List) {
          for (final raw in expectedRequests) {
            final expected = Map<String, dynamic>.from(raw as Map);
            final matched = adapter.requests.any(
              (request) => _matchesExpectedRequest(request, expected),
            );
            expect(
              matched,
              isTrue,
              reason:
                  '未发出预期请求 $expected，实际请求: '
                  '${adapter.requests.map((r) => r.toString()).toList()}',
            );
          }
        }

        expect(
          adapter.unmatched,
          isEmpty,
          reason:
              '存在未匹配的请求: ${adapter.unmatched.map((r) => r.toString()).toList()}',
        );
      } finally {
        engine.httpClient = null;
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      }
    });
  }
}

bool _matchesExpectedRequest(
  ReplayRequest request,
  Map<String, dynamic> expected,
) {
  final method = expected['method']?.toString().toUpperCase();
  if (method != null && request.method != method) return false;
  final path = expected['path']?.toString();
  if (path != null && request.path != path) return false;
  final urlContains = expected['urlContains']?.toString();
  if (urlContains != null && !request.url.contains(urlContains)) return false;
  final bodyContains = expected['bodyContains']?.toString();
  if (bodyContains != null && !request.body.contains(bodyContains)) {
    return false;
  }
  final query = expected['query'];
  if (query is Map) {
    for (final entry in query.entries) {
      final actual = request.query[entry.key.toString()];
      if (actual == null || actual != entry.value.toString()) return false;
    }
  }
  return true;
}
