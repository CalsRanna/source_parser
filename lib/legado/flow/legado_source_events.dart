import 'package:source_parser/database/source_service.dart';
import 'package:source_parser/legado/legado_source_engine.dart';
import 'package:source_parser/model/book_entity.dart';
import 'package:source_parser/model/chapter_entity.dart';

/// 把应用内书籍/章节模型转换为 Legado 事件回调所需的绑定，并触发书源事件。
class LegadoSourceEvents {
  LegadoSourceEvents._();

  static Map<String, Object?> bookBindings(BookEntity book) {
    return <String, Object?>{
      'bookUrl': book.url,
      'url': book.url,
      'tocUrl': book.catalogueUrl,
      'name': book.name,
      'author': book.author,
      'kind': book.category,
      'intro': book.introduction,
      'coverUrl': book.cover,
      'latestChapterTitle': book.latestChapter,
      'wordCount': book.words,
      'variable': '',
      'totalChapterNum': book.chapterCount,
      'durChapterIndex': book.chapterIndex,
    };
  }

  static Map<String, Object?> chapterBindings(
    ChapterEntity chapter, {
    String bookUrl = '',
  }) {
    return <String, Object?>{
      'url': chapter.url,
      'title': chapter.name,
      'baseUrl': chapter.url,
      'bookUrl': bookUrl,
      'resourceUrl': chapter.url,
      'isVip': chapter.isVip,
      'isPay': chapter.isPay,
      'variable': '',
    };
  }

  /// 触发书源 `ruleContent.callBackJs` 事件；书源不存在或不是 Legado 源时返回 false。
  static Future<bool> dispatchBookEvent(
    BookEntity book,
    String event, {
    ChapterEntity? chapter,
  }) async {
    try {
      if (book.sourceId <= 0 && book.url.isEmpty) return false;
      final sourceEntity = await SourceService().getBookSource(book.sourceId);
      if (!sourceEntity.isLegado || sourceEntity.rawSource.trim().isEmpty) {
        return false;
      }
      final engine = LegadoSourceEngine.instance;
      final source = engine.parseEntity(sourceEntity);
      if (source.ruleContent.callBackJs.trim().isEmpty) return false;
      return await engine.dispatchCallbackEvent(
        source,
        event,
        book: bookBindings(book),
        chapter: chapter == null
            ? null
            : chapterBindings(chapter, bookUrl: book.url),
        baseUrl: book.url,
      );
    } catch (_) {
      return false;
    }
  }
}
