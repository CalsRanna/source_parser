import 'package:source_parser/model/available_source_entity.dart';
import 'package:source_parser/model/book_entity.dart';
import 'package:source_parser/model/chapter_entity.dart';
import 'package:source_parser/model/cover_entity.dart';
import 'package:source_parser/model/source_entity.dart';
import 'package:source_parser/schema/book.dart';

/// 把 Legado 引擎输出的 [Book] / [ChapterEntity] 映射为应用 UI 与数据库模型。
class LegadoEntityMapper {
  LegadoEntityMapper._();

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

  static CoverEntity toCover(Book book) {
    return CoverEntity()..url = book.cover;
  }

  static List<ChapterEntity> bindChapters(
    List<ChapterEntity> chapters,
    int bookId,
  ) {
    return chapters
        .map((chapter) => chapter.copyWith(bookId: bookId))
        .toList();
  }
}
