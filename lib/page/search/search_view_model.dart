import 'dart:async';

import 'package:flutter/material.dart';
import 'package:signals/signals.dart';
import 'package:source_parser/database/source_service.dart';
import 'package:source_parser/legado/flow/legado_entity_mapper.dart';
import 'package:source_parser/legado/flow/legado_source_events.dart';
import 'package:source_parser/legado/legado_source_engine.dart';
import 'package:source_parser/model/information_entity.dart';
import 'package:source_parser/model/search_result_entity.dart';
import 'package:source_parser/model/source_entity.dart';
import 'package:source_parser/router/router.gr.dart';
import 'package:source_parser/schema/source.dart' as schema;
import 'package:source_parser/util/logger.dart';
import 'package:source_parser/util/semaphore.dart';
import 'package:source_parser/util/shared_preference_util.dart';

class SearchViewModel {
  final controller = TextEditingController();
  final isSearching = signal(false);
  final searchedResults = signal(<SearchResultEntity>[]);

  void clearController(BuildContext context) {
    _dismissMaterialBanner(context);
    controller.clear();
  }

  void dispose() {
    controller.dispose();
  }

  Future<void> initSignals() async {}

  void navigateInformationPage(
      BuildContext context, SearchResultEntity result) {
    removeCurrentMaterialBanner(context);
    var information = InformationEntity(
      book: result.book,
      chapters: [],
      availableSources: result.availableSources,
      covers: result.covers,
    );
    InformationRoute(information: information).push(context);
  }

  void removeCurrentMaterialBanner(BuildContext context) {
    ScaffoldMessenger.of(context).removeCurrentMaterialBanner();
  }

  Future<void> search(BuildContext context) async {
    searchedResults.value.clear();
    isSearching.value = true;
    _openMaterialBanner(context);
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
    stream.listen(_listenStream, onDone: () {
      isSearching.value = false;
      if (!context.mounted) return;
      _dismissMaterialBanner(context);
    }, onError: (error) {
      logger.e(error);
    });
  }

  void _dismissMaterialBanner(BuildContext context) {
    ScaffoldMessenger.of(context).hideCurrentMaterialBanner();
  }

  SearchResultEntity? _getExistingBook(SearchResultEntity result) {
    return searchedResults.value.where((item) {
      return item.book.name == result.book.name &&
          item.book.author == result.book.author;
    }).firstOrNull;
  }

  Future<SearchResultEntity?> _getFilteredResult(
      SearchResultEntity result) async {
    // var entity = BookEntity.fromJson(result.toJson());
    var searchFilter = await SharedPreferenceUtil.getSearchFilter();
    if (!searchFilter) return result;
    final conditionA = result.book.name.contains(controller.text);
    final conditionB = result.book.author.contains(controller.text);
    final filtered = conditionA || conditionB;
    return filtered ? result : null;
  }

  void _listenStream(SearchResultEntity result) async {
    final filteredResult = await _getFilteredResult(result);
    if (filteredResult == null) return;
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

  void _openMaterialBanner(BuildContext context) {
    var messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentMaterialBanner();
    var indicator = CircularProgressIndicator(strokeWidth: 1);
    var children = [
      SizedBox(height: 16, width: 16, child: indicator),
      const SizedBox(width: 8),
      Expanded(child: Text('正在搜索 “${controller.text}”')),
    ];
    var materialBanner = MaterialBanner(
      actions: [const SizedBox()],
      content: Row(children: children),
      dividerColor: Colors.transparent,
    );
    messenger.showMaterialBanner(materialBanner);
  }

  Stream<SearchResultEntity> _searchBooks(
    String credential,
    int maxConcurrent,
    Duration duration,
    Duration timeout,
  ) async* {
    final sources = await SourceService().getEnabledBookSources();
    final controller = StreamController<SearchResultEntity>();
    final semaphore = Semaphore(maxConcurrent);
    var closed = 0;
    Future<void> searchSource(SourceEntity source) async {
      await semaphore.acquire();
      try {
        final books = await LegadoSourceEngine.instance.search(
          schema.Source.fromJson(source.toJson()),
          credential,
        );
        for (final book in books) {
          controller.add(SearchResultEntity(
            book: LegadoEntityMapper.toBookEntity(
              book,
              sourceId: source.id,
            ),
            availableSources: [
              LegadoEntityMapper.toAvailableSource(book, source),
            ],
            covers: [LegadoEntityMapper.toCover(book)],
          ));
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
}
