import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:signals/signals.dart';
import 'package:wick/database/available_source_service.dart';
import 'package:wick/database/book_service.dart';
import 'package:wick/database/chapter_service.dart';
import 'package:wick/database/cover_service.dart';
import 'package:wick/database/source_service.dart';
import 'package:wick/legado/flow/legado_entity_mapper.dart';
import 'package:wick/legado/flow/legado_source_events.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';
import 'package:wick/model/available_source_entity.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/chapter_entity.dart';
import 'package:wick/model/cover_entity.dart';
import 'package:wick/model/information_entity.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/page/home/bookshelf_view/bookshelf_view_model.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/schema/source.dart' as schema;
import 'package:wick/util/parser.dart' show Parser;
import 'package:wick/util/parser_util.dart';

class InformationViewModel {
  final availableSources = signal(<AvailableSourceEntity>[]);
  final book = signal(BookEntity());
  final chapters = signal(<ChapterEntity>[]);
  final covers = signal(<CoverEntity>[]);
  final source = signal(SourceEntity());
  final isInShelf = signal(false);
  final isLoading = signal(false);

  InformationViewModel();

  Future<void> changeIsInShelf(BookEntity book) async {
    isInShelf.value = !isInShelf.value;
    var bookshelfViewModel = GetIt.instance.get<BookshelfViewModel>();
    if (isInShelf.value) {
      final storedBook = await _ensureBookInShelf(book);
      this.book.value = storedBook;
      bookshelfViewModel.books.value.add(storedBook);
      unawaited(
        LegadoSourceEvents.dispatchBookEvent(storedBook, 'addBookShelf'),
      );
    } else {
      bookshelfViewModel.books.value.removeWhere((item) => item.id == book.id);
      await BookService().destroyBook(book.id);
      await ChapterService().destroyChapters(book.id);
      unawaited(LegadoSourceEvents.dispatchBookEvent(book, 'delBookShelf'));
    }
  }

  /// 确保书籍已入库，并把当前详情页的可用书源、封面、章节关联到该书的真实主键。
  ///
  /// 不同书源可能存在同名书，必须使用插入返回的主键或按（书名 + 书源）匹配，
  /// 不能用书名回查，否则会把新书源的数据挂到旧书源的书籍上。
  Future<BookEntity> _ensureBookInShelf(BookEntity book) async {
    final service = BookService();
    var storedBook = await service.findBook(book);
    if (storedBook == null) {
      final chapterCount = chapters.value.isNotEmpty
          ? chapters.value.length
          : book.chapterCount;
      final id = await service.addBook(
        book.copyWith(chapterCount: chapterCount),
      );
      storedBook = book.copyWith(id: id, chapterCount: chapterCount);
    } else {
      storedBook = storedBook.copyWith(
        author: book.author.isEmpty ? storedBook.author : book.author,
        catalogueUrl: book.catalogueUrl.isEmpty
            ? storedBook.catalogueUrl
            : book.catalogueUrl,
        category: book.category.isEmpty ? storedBook.category : book.category,
        chapterCount: chapters.value.isNotEmpty
            ? chapters.value.length
            : (book.chapterCount > 0
                ? book.chapterCount
                : storedBook.chapterCount),
        cover: book.cover.isEmpty ? storedBook.cover : book.cover,
        introduction: book.introduction.isEmpty
            ? storedBook.introduction
            : book.introduction,
        latestChapter: book.latestChapter.isEmpty
            ? storedBook.latestChapter
            : book.latestChapter,
        status: book.status.isEmpty ? storedBook.status : book.status,
        updatedAt: book.updatedAt.isEmpty
            ? storedBook.updatedAt
            : book.updatedAt,
        url: book.url.isEmpty ? storedBook.url : book.url,
        words: book.words.isEmpty ? storedBook.words : book.words,
        sourceId: book.sourceId > 0 ? book.sourceId : storedBook.sourceId,
      );
      await service.updateBook(storedBook);
    }
    final bookId = storedBook.id;
    if (availableSources.value.isNotEmpty) {
      availableSources.value = availableSources.value
          .map((item) => item.copyWith(bookId: bookId))
          .toList();
      await AvailableSourceService()
          .addAvailableSources(availableSources.value);
    }
    if (covers.value.isNotEmpty) {
      covers.value = covers.value
          .map((item) => item.copyWith(bookId: bookId))
          .toList();
      await CoverService().addCovers(covers.value);
    }
    if (chapters.value.isNotEmpty) {
      chapters.value = chapters.value
          .map((item) => item.copyWith(bookId: bookId))
          .toList();
      await ChapterService().replaceChapters(bookId, chapters.value);
    }
    return storedBook;
  }

  Future<void> initSignals(InformationEntity information) async {
    var bookId = information.book.id;
    isInShelf.value = await BookService().checkIsInShelf(bookId);
    if (!isInShelf.value) {
      final existing = await BookService().findBook(information.book);
      if (existing != null) {
        bookId = existing.id;
        isInShelf.value = true;
      }
    }
    if (isInShelf.value) {
      book.value = await BookService().getBook(bookId);
      availableSources.value =
          await AvailableSourceService().getAvailableSources(bookId);
      chapters.value = await ChapterService().getChapters(bookId);
      covers.value = await CoverService().getCovers(bookId);
      var sourceId = book.value.sourceId;
      source.value = await SourceService().getBookSource(sourceId);
    } else {
      book.value = information.book;
      availableSources.value = information.availableSources;
      chapters.value = information.chapters;
      covers.value = information.covers;
      if (availableSources.value.isEmpty) {
        var stream = ParserUtil.instance.getAvailableSources(information.book);
        await for (var availableSource in stream) {
          availableSources.value = [...availableSources.value, availableSource];
        }
      }
      if (availableSources.value.isEmpty) return;
      var sourceId = availableSources.value.first.sourceId;
      source.value = await SourceService().getBookSource(sourceId);
      if (chapters.value.isEmpty) {
        isLoading.value = true;
        var source = await SourceService().getBookSource(this.source.value.id);
        var detailUrl = information.book.url.trim();
        var catalogueUrl = information.book.catalogueUrl.trim();
        if (catalogueUrl.isEmpty) {
          final resolved = await _resolveCatalogueUrl(
            detailUrl.isEmpty ? catalogueUrl : detailUrl,
            source,
          );
          if (resolved.isNotEmpty) {
            catalogueUrl = resolved;
            book.value = book.value.copyWith(catalogueUrl: catalogueUrl);
          }
        }
        chapters.value = await _getRemoteChapters(book.value, source);
        isLoading.value = false;
      }
    }
    await LegadoSourceEvents.registerCoverDecoders([book.value]);
  }

  Future<void> navigateAvailableSourcePage(BuildContext context) async {
    var availableSource = await AvailableSourceRoute(
      availableSources: availableSources.value,
      book: book.value,
    ).push<AvailableSourceEntity>(context);
    if (availableSource == null) return;
    var sourceId = availableSource.sourceId;
    source.value = await SourceService().getBookSource(sourceId);
    var detailUrl = availableSource.url.trim();
    var catalogueUrl = await _resolveCatalogueUrl(
      detailUrl.isEmpty ? book.value.url : detailUrl,
      source.value,
    );
    var updatedBook = book.value.copyWith(
      catalogueUrl: catalogueUrl,
      url: detailUrl.isEmpty ? book.value.url : detailUrl,
      sourceId: sourceId,
    );
    chapters.value = await _getRemoteChapters(updatedBook, source.value);
    book.value = updatedBook.copyWith(
      chapterCount: chapters.value.length,
    );
    if (isInShelf.value) {
      await BookService().updateBook(book.value);
      await ChapterService().destroyChapters(book.value.id);
      await ChapterService().addChapters(chapters.value);
      var bookshelfViewModel = GetIt.instance.get<BookshelfViewModel>();
      bookshelfViewModel.initSignals();
    }
  }

  void navigateCataloguePage(BuildContext context) {
    CatalogueRoute(
      book: book.value,
      chapters: chapters.value,
    ).push(context);
  }

  Future<void> navigateReaderPage(BuildContext context, BookEntity book) async {
    BookEntity storedBook;
    if (!isInShelf.value) {
      storedBook = await _ensureBookInShelf(book);
      this.book.value = storedBook;
      isInShelf.value = true;
      GetIt.instance.get<BookshelfViewModel>().books.value.add(storedBook);
      unawaited(
        LegadoSourceEvents.dispatchBookEvent(storedBook, 'addBookShelf'),
      );
    } else {
      storedBook = book.id > 0
          ? await BookService().getBook(book.id)
          : await BookService().findBook(book) ?? book;
    }
    if (!context.mounted) return;
    ReaderRoute(book: storedBook).push(context);
  }

  Future<void> refreshAvailableSources() async {
    availableSources.value =
        await AvailableSourceService().getAvailableSources(book.value.id);
    if (availableSources.value.isNotEmpty) return;
    var stream = ParserUtil.instance.getAvailableSources(book.value);
    await for (var availableSource in stream) {
      availableSources.value = [...availableSources.value, availableSource];
    }
  }

  void toggleArchive() {
    book.value = book.value.copyWith(archive: !book.value.archive);
    if (isInShelf.value) {
      BookService().updateBook(book.value);
      var bookshelfViewModel = GetIt.instance.get<BookshelfViewModel>();
      bookshelfViewModel.initSignals();
    }
  }

  /// 解析书籍详情页对应的目录地址（走 Legado 详情规则）。
  Future<String> _resolveCatalogueUrl(String url, SourceEntity source) async {
    url = url.trim();
    if (url.isEmpty) return '';
    try {
      final info = await LegadoSourceEngine.instance.getInformation(
        schema.Source.fromJson(source.toJson()),
        url,
      );
      final catalogueUrl = info.catalogueUrl.trim();
      return catalogueUrl.isEmpty ? url : catalogueUrl;
    } catch (_) {
      return url;
    }
  }

  Future<List<ChapterEntity>> _getRemoteChapters(
      BookEntity book, SourceEntity source) async {
    var catalogueUrl = book.catalogueUrl.trim();
    if (catalogueUrl.isEmpty) catalogueUrl = book.url.trim();
    final stream = await Parser.getChapters(
      book.name,
      catalogueUrl,
      schema.Source.fromJson(source.toJson()),
      Duration.zero,
      Duration.zero,
      bookUrl: book.url.isEmpty ? null : book.url,
    );
    final chapters = await stream.toList();
    return LegadoEntityMapper.bindChapters(chapters, book.id);
  }
}
