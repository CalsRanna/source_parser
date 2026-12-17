import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:signals/signals.dart';
import 'package:source_parser/database/available_source_service.dart';
import 'package:source_parser/database/book_service.dart';
import 'package:source_parser/database/chapter_service.dart';
import 'package:source_parser/database/cover_service.dart';
import 'package:source_parser/database/source_service.dart';
import 'package:source_parser/legado/flow/legado_entity_mapper.dart';
import 'package:source_parser/legado/flow/legado_source_events.dart';
import 'package:source_parser/legado/legado_source_engine.dart';
import 'package:source_parser/model/available_source_entity.dart';
import 'package:source_parser/model/book_entity.dart';
import 'package:source_parser/model/chapter_entity.dart';
import 'package:source_parser/model/cover_entity.dart';
import 'package:source_parser/model/information_entity.dart';
import 'package:source_parser/model/source_entity.dart';
import 'package:source_parser/page/home/bookshelf_view/bookshelf_view_model.dart';
import 'package:source_parser/router/router.gr.dart';
import 'package:source_parser/schema/source.dart' as schema;
import 'package:source_parser/util/parser.dart' show Parser;
import 'package:source_parser/util/parser_util.dart';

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
      bookshelfViewModel.books.value.add(book);
      await BookService().addBook(book);
      var newBook = await BookService().getBookByName(book.name);
      availableSources.value = availableSources.value
          .map((item) => item.copyWith(bookId: newBook.id))
          .toList();
      await AvailableSourceService()
          .addAvailableSources(availableSources.value);
      covers.value = covers.value
          .map((item) => item.copyWith(bookId: newBook.id))
          .toList();
      await CoverService().addCovers(covers.value);
      chapters.value = chapters.value
          .map((item) => item.copyWith(bookId: newBook.id))
          .toList();
      await ChapterService().addChapters(chapters.value);
      unawaited(LegadoSourceEvents.dispatchBookEvent(book, 'addBookShelf'));
    } else {
      bookshelfViewModel.books.value.removeWhere((item) => item.id == book.id);
      await BookService().destroyBook(book.id);
      unawaited(LegadoSourceEvents.dispatchBookEvent(book, 'delBookShelf'));
    }
  }

  Future<void> initSignals(InformationEntity information) async {
    var bookId = information.book.id;
    isInShelf.value = await BookService().checkIsInShelf(bookId);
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
    if (!isInShelf.value) {
      var copiedBook = book.copyWith(chapterCount: chapters.value.length);
      await BookService().addBook(copiedBook);
      var storedBook = await BookService().getBookByName(book.name);
      availableSources.value = availableSources.value
          .map((item) => item.copyWith(bookId: storedBook.id))
          .toList();
      await AvailableSourceService()
          .addAvailableSources(availableSources.value);
      covers.value = covers.value
          .map((item) => item.copyWith(bookId: storedBook.id))
          .toList();
      await CoverService().addCovers(covers.value);
      chapters.value = chapters.value
          .map((item) => item.copyWith(bookId: storedBook.id))
          .toList();
      await ChapterService().addChapters(chapters.value);
      isInShelf.value = true;
      unawaited(LegadoSourceEvents.dispatchBookEvent(book, 'addBookShelf'));
    }
    var storedBook = await BookService().getBookByName(book.name);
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
