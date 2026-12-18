import 'dart:async';

import 'package:flutter/material.dart';
import 'package:signals/signals.dart';
import 'package:wick/database/source_service.dart';
import 'package:wick/legado/flow/legado_entity_mapper.dart';
import 'package:wick/legado/flow/legado_source_events.dart';
import 'package:wick/model/information_entity.dart';
import 'package:wick/model/search_result_entity.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/page/search/search_blocked_source.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/schema/source.dart' as schema;
import 'package:wick/util/logger.dart';
import 'package:wick/util/semaphore.dart';
import 'package:wick/util/shared_preference_util.dart';
import 'package:wick_engine/legado/interaction/legado_interaction_scope.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';

class SearchViewModel {
  final controller = TextEditingController();
  final isSearching = signal(false);
  final searchedResults = signal(<SearchResultEntity>[]);

  /// 搜索时被拦截的「需要登录或验证」书源，待用户处理后重新搜索。
  final blockedSources = signal(<SearchBlockedSource>[]);

  /// 已标记为需要交互的书源 key；后续搜索直接跳过，避免重复触发。
  final Set<String> _suppressedSourceKeys = {};

  int _searchToken = 0;

  void clearController() {
    controller.clear();
  }

  void dispose() {
    controller.dispose();
  }

  Future<void> initSignals() async {}

  void navigateInformationPage(
    BuildContext context,
    SearchResultEntity result,
  ) {
    var information = InformationEntity(
      book: result.book,
      chapters: [],
      availableSources: result.availableSources,
      covers: result.covers,
    );
    InformationRoute(information: information).push(context);
  }

  Future<void> search() async {
    final token = ++_searchToken;
    searchedResults.value.clear();
    isSearching.value = true;
    var credential = controller.text;
    var storedCacheDuration = await SharedPreferenceUtil.getCacheDuration();
    var cacheDuration = Duration(hours: storedCacheDuration);
    var storedTimeout = await SharedPreferenceUtil.getTimeout();
    var timeout = Duration(seconds: storedTimeout);
    var maxConcurrent = await SharedPreferenceUtil.getMaxConcurrent();
    var stream = _searchBooks(
      credential,
      maxConcurrent,
      cacheDuration,
      timeout,
    );
    _listen(stream, token);
  }

  void _listen(Stream<SearchResultEntity> stream, int token) {
    stream.listen(
      (result) {
        if (token != _searchToken) return;
        _listenStream(result, token);
      },
      onDone: () {
        if (token != _searchToken) return;
        isSearching.value = false;
      },
      onError: (error) {
        logger.e(error);
      },
    );
  }

  /// 停止当前搜索并忽略尚未返回的结果。
  void stopSearch() {
    _searchToken++;
    isSearching.value = false;
  }

  /// 用户处理完某个被拦截书源后：解除跳过标记并从待处理列表移除，
  /// 仅重新搜索该书源并把结果合并到当前列表。
  ///
  /// [interactive] 为 true 时允许该书源在本次重试中拉起验证码弹窗或 WebView
  /// （单源顺序执行，不会出现多个弹窗排队轰炸）。
  Future<void> retryBlockedSource(
    SearchBlockedSource item, {
    bool interactive = false,
  }) async {
    _suppressedSourceKeys.remove(item.key);
    blockedSources.value = blockedSources.value
        .where((entry) => entry.key != item.key)
        .toList();
    final token = ++_searchToken;
    isSearching.value = true;
    var credential = controller.text;
    var storedCacheDuration = await SharedPreferenceUtil.getCacheDuration();
    var cacheDuration = Duration(hours: storedCacheDuration);
    var storedTimeout = await SharedPreferenceUtil.getTimeout();
    var timeout = Duration(seconds: storedTimeout);
    var maxConcurrent = await SharedPreferenceUtil.getMaxConcurrent();
    final stream = _searchBooks(
      credential,
      maxConcurrent,
      cacheDuration,
      timeout,
      onlySourceKey: item.key,
      interactive: interactive,
    );
    _listen(stream, token);
  }

  SearchResultEntity? _getExistingBook(SearchResultEntity result) {
    return searchedResults.value.where((item) {
      return item.book.name == result.book.name &&
          item.book.author == result.book.author;
    }).firstOrNull;
  }

  Future<SearchResultEntity?> _getFilteredResult(
    SearchResultEntity result,
  ) async {
    // var entity = BookEntity.fromJson(result.toJson());
    var searchFilter = await SharedPreferenceUtil.getSearchFilter();
    if (!searchFilter) return result;
    final conditionA = result.book.name.contains(controller.text);
    final conditionB = result.book.author.contains(controller.text);
    final filtered = conditionA || conditionB;
    return filtered ? result : null;
  }

  void _listenStream(SearchResultEntity result, int token) async {
    final filteredResult = await _getFilteredResult(result);
    if (filteredResult == null || token != _searchToken) return;
    var existingBook = _getExistingBook(filteredResult);
    if (existingBook == null) {
      await LegadoSourceEvents.registerCoverDecoders([filteredResult.book]);
      searchedResults.value = [...searchedResults.value, filteredResult];
      return;
    }
    // existingBook.sources.addAll(filteredBook.sources);
    if (filteredResult.book.introduction.length >
        existingBook.book.introduction.length) {
      existingBook.book.introduction = filteredResult.book.introduction;
    }
    if (filteredResult.book.cover.length > existingBook.book.cover.length) {
      existingBook.book.cover = filteredResult.book.cover;
      await LegadoSourceEvents.registerCoverDecoders([existingBook.book]);
    }
    existingBook.covers.addAll(filteredResult.covers);
    existingBook.availableSources.addAll(filteredResult.availableSources);
    searchedResults.value = [...searchedResults.value];
  }

  Stream<SearchResultEntity> _searchBooks(
    String credential,
    int maxConcurrent,
    Duration duration,
    Duration timeout, {
    String? onlySourceKey,
    bool interactive = false,
  }) async* {
    var sources = await SourceService().getEnabledBookSources();
    if (onlySourceKey != null) {
      sources = sources
          .where((source) => _sourceKey(source) == onlySourceKey)
          .toList();
    } else {
      sources = sources
          .where(
            (source) => !_suppressedSourceKeys.contains(_sourceKey(source)),
          )
          .toList();
    }
    final controller = StreamController<SearchResultEntity>();
    final semaphore = Semaphore(maxConcurrent);
    var closed = 0;
    Future<void> searchSource(SourceEntity source) async {
      await semaphore.acquire();
      try {
        final books = await LegadoSourceEngine.instance.search(
          schema.Source.fromJson(source.toJson()),
          credential,
          // 全书源并发搜索时禁止书源拉起登录页、WebView、验证码与 Toast，
          // 被拦截的请求记账为待处理书源，避免连续弹窗打断用户。
          interactive: interactive,
          onInteractionBlocked: (request) {
            _registerBlockedSource(source, request);
          },
        );
        for (final book in books) {
          controller.add(
            SearchResultEntity(
              book: LegadoEntityMapper.toBookEntity(book, sourceId: source.id),
              availableSources: [
                LegadoEntityMapper.toAvailableSource(book, source),
              ],
              covers: [LegadoEntityMapper.toCover(book)],
            ),
          );
        }
      } catch (_) {
        // 单个书源失败时跳过。
      } finally {
        semaphore.release();
        closed++;
        if (closed == sources.length) controller.close();
      }
    }

    for (final source in sources) {
      // 每个书源独立并发，不阻塞后续书源派发。
      unawaited(searchSource(source));
    }
    if (sources.isEmpty) controller.close();
    yield* controller.stream;
  }

  String _sourceKey(SourceEntity source) {
    return source.url.isNotEmpty ? source.url : '${source.id}';
  }

  void _registerBlockedSource(
    SourceEntity source,
    LegadoInteractionRequest request,
  ) {
    final kind = request.kind;
    final key = _sourceKey(source);
    _suppressedSourceKeys.add(key);
    final current = blockedSources.value;
    final existing = current.where((entry) => entry.key == key).firstOrNull;
    if (existing != null) {
      if (existing.kind == kind) return;
      blockedSources.value = [
        for (final entry in current)
          if (entry.key == key)
            SearchBlockedSource(
              source: source,
              kind: kind,
              url: request.url,
            )
          else
            entry,
      ];
      return;
    }
    blockedSources.value = [
      ...current,
      SearchBlockedSource(source: source, kind: kind, url: request.url),
    ];
  }
}
