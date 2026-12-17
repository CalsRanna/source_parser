import 'package:wick/database/service.dart';
import 'package:wick/model/chapter_entity.dart';

class ChapterService {
  Future<void> addChapters(List<ChapterEntity> chapters) async {
    var data = chapters.map((chapter) {
      var json = chapter.toJson();
      json.remove('id');
      return json;
    }).toList();
    var laconic = DatabaseService.instance.laconic;
    await laconic.table('chapters').insert(data);
  }

  /// 用新的章节列表替换指定书籍的全部章节。
  Future<void> replaceChapters(int bookId, List<ChapterEntity> chapters) async {
    await destroyChapters(bookId);
    if (chapters.isEmpty) return;
    await addChapters(chapters);
  }

  Future<void> destroyChapters(int bookId) async {
    var laconic = DatabaseService.instance.laconic;
    await laconic.table('chapters').where('book_id', bookId).delete();
  }

  Future<List<ChapterEntity>> getChapters(int bookId) async {
    var laconic = DatabaseService.instance.laconic;
    var chapters = await laconic
        .table('chapters')
        .where('book_id', bookId)
        .get();
    return chapters
        .map((chapter) => ChapterEntity.fromJson(chapter.toMap()))
        .toList();
  }
}
