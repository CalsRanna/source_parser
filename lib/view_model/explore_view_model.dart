import 'dart:convert';

import 'package:signals/signals_flutter.dart';
import 'package:source_parser/database/source_service.dart';
import 'package:source_parser/model/explore.dart';
import 'package:source_parser/schema/book.dart';
import 'package:source_parser/schema/source.dart';
import 'package:source_parser/util/parser.dart';
import 'package:source_parser/view_model/app_setting_view_model.dart';

class ExploreViewModel {
  final exploreBooks = signal<List<ExploreResult>>([]);
  final loading = signal(false);
  final loadingMore = signal(false);
  final hasMore = signal(false);
  final settingViewModel = AppSettingViewModel();
  final _sourceService = SourceService();

  /// 当前已加载到的页码。
  int currentPage = 1;

  Source? _source;
  int _requestToken = 0;

  Future<void> initSignals() async {
    _requestToken++;
    currentPage = 1;
    hasMore.value = false;
    loadingMore.value = false;
    loading.value = true;
    try {
      await _loadExploreBooks();
    } finally {
      loading.value = false;
    }
  }

  /// 下拉刷新：重置到第一页。
  Future<void> refresh() async {
    _requestToken++;
    currentPage = 1;
    hasMore.value = false;
    loadingMore.value = false;
    await _loadExploreBooks();
  }

  /// 上拉加载下一页，返回加载完成后是否仍有更多数据。
  Future<bool> loadMore() async {
    if (!hasMore.value || loadingMore.value || loading.value) {
      return hasMore.value;
    }
    final source = _source;
    if (source == null) return false;
    final token = _requestToken;
    final nextPage = currentPage + 1;
    loadingMore.value = true;
    try {
      final results = await _fetchExplore(
        source,
        page: nextPage,
        onlyPaging: true,
      );
      if (token != _requestToken) return hasMore.value;
      final merged = _mergeResults(exploreBooks.value, results);
      final added = _countBooks(merged) > _countBooks(exploreBooks.value);
      if (added) {
        currentPage = nextPage;
        hasMore.value = merged.any((result) => result.hasMore);
      } else {
        // 没有新书时停止翻页，避免对不会翻页的源重复请求。
        hasMore.value = false;
      }
      exploreBooks.value = merged;
      return hasMore.value;
    } catch (_) {
      return hasMore.value;
    } finally {
      if (token == _requestToken) loadingMore.value = false;
    }
  }

  /// 为指定发现分类加载某一页书籍（“更多”列表翻页用）。
  Future<List<Book>> loadCategoryPage(
    String categoryKey, {
    required int page,
  }) async {
    final source = _source;
    if (source == null || categoryKey.isEmpty) return const [];
    final setting = settingViewModel.setting.value;
    final duration = Duration(hours: setting?.cacheDuration.floor() ?? 4);
    final timeout = Duration(milliseconds: setting?.timeout ?? 30000);
    return Parser.getExploreCategory(
      source,
      categoryKey,
      duration,
      timeout,
      page: page,
    );
  }

  Future<void> _loadExploreBooks() async {
    await settingViewModel.initSignals();
    final token = _requestToken;
    final sourceId = settingViewModel.setting.value?.exploreSource ?? 0;
    if (sourceId == 0) {
      _source = null;
      exploreBooks.value = [];
      hasMore.value = false;
      return;
    }

    final sourceEntity = await _sourceService.getBookSource(sourceId);

    // Convert SourceEntity to Source
    final source = Source.fromJson(sourceEntity.toJson());
    _source = source;

    final exploreJsonString = source.exploreJson;
    if (!source.isLegado && exploreJsonString.isEmpty) {
      exploreBooks.value = [];
      hasMore.value = false;
      return;
    }

    final results = await _fetchExplore(source, page: 1);
    if (token != _requestToken) return;
    currentPage = 1;
    exploreBooks.value = results;
    hasMore.value = results.any((result) => result.hasMore);
  }

  Future<List<ExploreResult>> _fetchExplore(
    Source source, {
    required int page,
    bool onlyPaging = false,
  }) async {
    final setting = settingViewModel.setting.value;
    final duration = Duration(hours: setting?.cacheDuration.floor() ?? 4);
    final timeout = Duration(milliseconds: setting?.timeout ?? 30000);
    final maxConcurrent = setting?.maxConcurrent.floor() ?? 16;

    final results = await Parser.getExplore(
      source,
      duration,
      timeout,
      maxConcurrent,
      page: page,
      onlyPaging: onlyPaging,
    );

    if (!source.isLegado) {
      final exploreJsonString = source.exploreJson;
      if (exploreJsonString.isNotEmpty) {
        final exploreJson = jsonDecode(exploreJsonString);
        results.sort((a, b) {
          final aOrder = exploreJson
              .indexWhere((config) => config['title'])
              .toList()
              .indexOf(a.title);
          final bOrder = exploreJson
              .indexWhere((config) => config['title'])
              .toList()
              .indexOf(b.title);
          return aOrder.compareTo(bOrder);
        });
      }
    }
    return results;
  }

  int _countBooks(List<ExploreResult> results) {
    var count = 0;
    for (final result in results) {
      count += result.books.length;
    }
    return count;
  }

  /// 将新一页的分类结果合并进已有结果，按分类对齐并去重书籍。
  List<ExploreResult> _mergeResults(
    List<ExploreResult> existing,
    List<ExploreResult> incoming,
  ) {
    final merged = <ExploreResult>[
      for (final result in existing)
        ExploreResult(
          layout: result.layout,
          title: result.title,
          books: List.of(result.books),
          key: result.key,
          hasMore: result.hasMore,
        ),
    ];
    final indexByKey = <String, int>{};
    for (var i = 0; i < merged.length; i++) {
      indexByKey[_matchKey(merged[i])] = i;
    }
    for (final result in incoming) {
      final key = _matchKey(result);
      final index = indexByKey[key];
      if (index == null) {
        merged.add(result);
        indexByKey[key] = merged.length - 1;
        continue;
      }
      final target = merged[index];
      final seen = target.books.map((book) => book.url).toSet();
      var added = 0;
      for (final book in result.books) {
        if (seen.add(book.url)) {
          target.books.add(book);
          added++;
        }
      }
      target.hasMore = result.hasMore && added > 0;
    }
    return merged;
  }

  String _matchKey(ExploreResult result) {
    if (result.key.isNotEmpty) return result.key;
    return result.title;
  }
}
