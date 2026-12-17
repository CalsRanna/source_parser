import 'package:wick/model/available_source_entity.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/chapter_entity.dart';
import 'package:wick/model/cover_entity.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/schema/book.dart';
import 'package:wick_engine/legado/model/chapter.dart';

/// 把 Legado 引擎输出的 [Book] / [ChapterEntity] 映射为应用 UI 与数据库模型。
class LegadoEntityMapper {
  LegadoEntityMapper._();

  static List<ChapterEntity> bindChapters(
    List<LegadoChapter> chapters,
    int bookId,
  ) {
    return chapters
        .map(
          (chapter) => ChapterEntity()
            ..name = chapter.name
            ..url = chapter.url
            ..isVip = chapter.isVip
            ..isPay = chapter.isPay
            ..bookId = bookId,
        )
        .toList();
  }

  static AvailableSourceEntity toAvailableSource(
    Book book,
    SourceEntity source,
  ) {
    return AvailableSourceEntity()
      ..name = source.name
      ..url = book.url
      ..latestChapter = book.latestChapter
      ..sourceId = source.id;
  }

  static BookEntity toBookEntity(Book book, {int? sourceId}) {
    return BookEntity()
      ..author = book.author
      ..archive = book.archive
      ..catalogueUrl = book.catalogueUrl
      ..category = book.category
      ..chapterCount = book.chapters.length
      ..cover = book.cover
      ..introduction = book.introduction
      ..latestChapter = book.latestChapter
      ..name = book.name
      ..status = book.status
      ..updatedAt = book.updatedAt
      ..url = book.url
      ..words = book.words
      ..sourceId = sourceId ?? book.sourceId;
  }

  static CoverEntity toCover(Book book) {
    return CoverEntity()..url = book.cover;
  }
}
