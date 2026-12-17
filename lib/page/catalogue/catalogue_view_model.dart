import 'package:flutter/widgets.dart';
import 'package:signals/signals.dart';
import 'package:wick/component/catalogue_list_view.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/database/book_service.dart';
import 'package:wick/database/chapter_service.dart';
import 'package:wick/database/source_service.dart';
import 'package:wick/legado/flow/legado_entity_mapper.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/chapter_entity.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/schema/source.dart' as schema;
import 'package:wick/util/chapter_cache.dart';
import 'package:wick/util/parser.dart' show Parser;

class CatalogueViewModel {
  final book = signal(BookEntity());
  final chapters = signal(<ChapterEntity>[]);
  final position = signal(StringConfig.toBottom);
  final listKey = GlobalKey<CatalogueListViewState>();

  Future<bool> checkChapter(int index) async {
    var chapter = chapters.value.elementAt(index);
    return ChapterCache.isCached(book.value.name, chapter.url);
  }

  Future<void> initSignals({
    required BookEntity book,
    List<ChapterEntity>? chapters,
  }) async {
    this.book.value = book;
    if (chapters != null) {
      this.chapters.value = chapters;
      return;
    }
    var isInShelf = await BookService().checkIsInShelf(this.book.value.id);
    if (isInShelf) {
      this.chapters.value = await ChapterService().getChapters(
        this.book.value.id,
      );
    }
  }

  void navigateReaderPage(BuildContext context, int index) {
    Navigator.of(context).pop(index);
  }

  Future<void> refreshChapters() async {
    var source = await SourceService().getBookSource(book.value.sourceId);
    var updatedChapters = await _getRemoteChapters(book.value, source);
    chapters.value = updatedChapters;
    book.value = book.value.copyWith(chapterCount: updatedChapters.length);
    var isInShelf = await BookService().checkIsInShelf(book.value.id);
    if (isInShelf) {
      if (updatedChapters.isEmpty) return;
      var chapterServer = ChapterService();
      await chapterServer.destroyChapters(book.value.id);
      await chapterServer.addChapters(chapters.value);
      await BookService().updateBook(book.value);
    }
  }

  void updatePosition() {
    var position = this.position.value == StringConfig.toTop
        ? CatalogueScrollPosition.top
        : CatalogueScrollPosition.center;
    listKey.currentState?.scrollToPosition(position);
    this.position.value = this.position.value == StringConfig.toTop
        ? StringConfig.toBottom
        : StringConfig.toTop;
  }

  Future<List<ChapterEntity>> _getRemoteChapters(
    BookEntity book,
    SourceEntity source,
  ) async {
    final stream = await Parser.getChapters(
      book.name,
      book.catalogueUrl,
      schema.Source.fromJson(source.toJson()),
      Duration.zero,
      Duration.zero,
      bookUrl: book.url.isEmpty ? null : book.url,
    );
    final chapters = await stream.toList();
    return LegadoEntityMapper.bindChapters(chapters, book.id);
  }
}
