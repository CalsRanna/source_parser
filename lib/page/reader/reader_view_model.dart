import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart' hide Theme;
import 'package:signals/signals_flutter.dart';
import 'package:source_parser/component/reader/reader_controller.dart';
import 'package:source_parser/config/string_config.dart';
import 'package:source_parser/database/book_service.dart';
import 'package:source_parser/database/chapter_service.dart';
import 'package:source_parser/database/source_service.dart';
import 'package:source_parser/model/available_source_entity.dart';
import 'package:source_parser/model/chapter_entity.dart';
import 'package:source_parser/model/source_entity.dart';
import 'package:source_parser/model/book_entity.dart';
import 'package:source_parser/page/reader/local_reader_delegate.dart';
import 'package:source_parser/router/router.gr.dart';
import 'package:source_parser/util/dialog_util.dart';
import 'package:source_parser/util/semaphore.dart';
import 'package:source_parser/util/shared_preference_util.dart';
import 'package:source_parser/util/string_extension.dart';

class ReaderViewModel {
  BookEntity book;
  late final LocalReaderDelegate delegate;
  late final ReaderController controller;

  final showCacheIndicator = signal(false);
  final downloadAmount = signal(0);
  final downloadSucceed = signal(0);
  final downloadFailed = signal(0);

  late final progress = computed(() {
    if (downloadAmount.value == 0) return 0.0;
    return (downloadSucceed.value + downloadFailed.value) /
        downloadAmount.value;
  });

  ReaderViewModel({required this.book}) {
    delegate = LocalReaderDelegate(book: book);
    controller = ReaderController(
      delegate: delegate,
      initialPageIndex: book.pageIndex,
      progressDebounceDuration: const Duration(seconds: 1),
    );
  }

  // --- 本地特有功能 ---

  void downloadChapters(BuildContext context, int amount) async {
    var realAmount = amount;
    var total = delegate.chapters.length;
    if (amount == 0) {
      realAmount = total - (controller.chapterIndex.value + 1);
    }
    realAmount = min(realAmount, total - (controller.chapterIndex.value + 1));
    realAmount = max(realAmount, 0);
    downloadAmount.value = realAmount;
    downloadSucceed.value = 0;
    downloadFailed.value = 0;
    if (realAmount <= 0) {
      DialogUtil.snackBar(StringConfig.noCacheChapter);
      return;
    }
    showCacheIndicator.value = true;
    final startIndex = controller.chapterIndex.value + 1;
    final endIndex = min(startIndex + realAmount, total);
    var concurrent = await SharedPreferenceUtil.getMaxConcurrent();
    final semaphore = Semaphore(max(1, concurrent));
    List<Future<void>> futures = [];
    for (var i = startIndex; i < endIndex; i++) {
      futures.add(_downloadChapter(i, semaphore));
    }
    await Future.wait(futures);
    if (!context.mounted) return;
    DialogUtil.snackBar(StringConfig.cacheCompleted.format([
      downloadSucceed.value,
      downloadFailed.value,
    ]));
    await Future.delayed(const Duration(seconds: 1));
    showCacheIndicator.value = false;
    downloadAmount.value = 0;
    downloadSucceed.value = 0;
    downloadFailed.value = 0;
  }

  // --- 生命周期 ---

  Future<void> initSignals() async {
    await controller.init();
  }

  Future<void> navigateAvailableSourcePage(BuildContext context) async {
    var copiedBook = book.copyWith(sourceId: delegate.source.id);
    var availableSource = await AvailableSourceRoute(
      availableSources: delegate.availableSources,
      book: copiedBook,
    ).push<AvailableSourceEntity>(context);
    await delegate.reloadAvailableSources();
    if (availableSource == null) return;
    final switchError = await switchSource(availableSource);
    if (!context.mounted) return;
    if (switchError != null) {
      DialogUtil.snackBar(switchError);
    }
  }

  /// 切换当前书籍的书源。
  ///
  /// 成功返回 null；失败返回错误提示，并保证加载框关闭、翻页状态与本地的
  /// 书源/目录/章节数据保持不变。可替换 [catalogueUrlLoader]、
  /// [chaptersLoader]、[sourceLoader] 以便测试注入。
  Future<String?> switchSource(
    AvailableSourceEntity availableSource, {
    Future<String> Function(String url)? catalogueUrlLoader,
    Future<List<ChapterEntity>> Function()? chaptersLoader,
    Future<SourceEntity> Function(int sourceId)? sourceLoader,
  }) async {
    final sourceId = availableSource.sourceId;
    final url = availableSource.url;
    if (url.trim().isEmpty) {
      return StringConfig.switchSourceFailed;
    }
    final previousSource = delegate.source;
    final previousCatalogueUrl = delegate.catalogueUrl;
    final previousChapters = delegate.chapters;
    final previousChapterIndex = controller.chapterIndex.value;
    final previousPageIndex = controller.pageIndex.value;
    controller.isRotating = true;
    DialogUtil.loading();
    var loadingShown = true;
    void hideLoading() {
      if (!loadingShown) return;
      loadingShown = false;
      DialogUtil.dismiss();
    }

    void rollback() {
      delegate.source = previousSource;
      delegate.catalogueUrl = previousCatalogueUrl;
      delegate.chapters = previousChapters;
      controller.isRotating = false;
      controller.chapterIndex.value =
          previousChapterIndex.clamp(0, max(previousChapters.length - 1, 0));
      controller.pageIndex.value = previousPageIndex;
      controller.resetChapterBuffer();
      controller.currentChapterContent.value = '';
      controller.error.value = '';
    }

    try {
      final newSource =
          await (sourceLoader ?? SourceService().getBookSource)(sourceId);
      delegate.source = newSource;
      final loadCatalogueUrl =
          catalogueUrlLoader ?? delegate.getRemoteCatalogueUrl;
      final loadChapters =
          chaptersLoader ?? () => delegate.getRemoteChapters(bookUrl: url);
      final updatedCatalogueUrl = await loadCatalogueUrl(url);
      delegate.catalogueUrl = updatedCatalogueUrl;
      final updatedChapters = await loadChapters();
      if (updatedChapters.isEmpty) {
        rollback();
        hideLoading();
        return StringConfig.chapterNotFound;
      }
      delegate.chapters = updatedChapters;
      final targetIndex =
          min(controller.chapterIndex.value, updatedChapters.length - 1);
      final updatedBook = book.copyWith(
        catalogueUrl: updatedCatalogueUrl,
        chapterCount: updatedChapters.length,
        sourceId: sourceId,
        url: url,
      );
      try {
        await ChapterService().destroyChapters(book.id);
        await ChapterService().addChapters(updatedChapters);
        await BookService().updateBook(updatedBook);
      } catch (_) {
        await _restorePersistedChapters(previousChapters);
        rollback();
        hideLoading();
        await _reloadCurrentChapter();
        return StringConfig.switchSourceFailed;
      }
      book = updatedBook;
      delegate.book = updatedBook;
      controller.clearLayoutCache();
      controller.chapterIndex.value = targetIndex;
      controller.pageIndex.value = 0;
      controller.resetChapterBuffer();
      controller.currentChapterContent.value = '';
      controller.error.value = '';
      controller.preloadPreviousChapter();
      controller.preloadNextChapter();
      hideLoading();
      controller.isRotating = false;
      unawaited(_reloadCurrentChapter());
      return null;
    } catch (_) {
      rollback();
      hideLoading();
      await _reloadCurrentChapter();
      return StringConfig.switchSourceFailed;
    }
  }

  Future<void> _reloadCurrentChapter() async {
    controller.isRotating = false;
    await controller.loadCurrentChapter();
    if (controller.error.value.isNotEmpty) return;
    if (!controller.isImageMode.value) {
      controller.preloadPreviousChapter();
      controller.preloadNextChapter();
    }
  }

  Future<void> _restorePersistedChapters(
    List<ChapterEntity> previousChapters,
  ) async {
    if (previousChapters.isEmpty) return;
    try {
      await ChapterService().destroyChapters(book.id);
      await ChapterService().addChapters(previousChapters);
    } catch (_) {
      // 数据库恢复失败时保持内存中的旧章节。
    }
  }

  Future<void> navigateCataloguePage(BuildContext context) async {
    var currentState =
        book.copyWith(chapterIndex: controller.chapterIndex.value);
    var index = await CatalogueRoute(
      book: currentState,
      chapters: delegate.chapters,
    ).push<int>(context);
    if (index == null) return;
    await controller.jumpToChapter(index);
  }

  void navigateReplacementPage(BuildContext context) {
    ReaderReplacementRoute(book: book).push(context);
  }

  Future<void> syncBookshelf() async {
    await delegate.onLeave();
  }

  // --- Private helpers ---

  Future<void> _downloadChapter(int index, Semaphore semaphore) async {
    await semaphore.acquire();
    try {
      await delegate.precacheChapter(index);
      downloadSucceed.value++;
    } catch (e) {
      downloadFailed.value++;
    } finally {
      semaphore.release();
    }
  }
}
