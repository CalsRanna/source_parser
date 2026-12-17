import 'package:wick/database/service.dart';
import 'package:wick/model/book_entity.dart';

class BookService {
  /// 插入书籍并返回数据库主键。
  ///
  /// 调用方必须使用返回的主键关联章节、可用书源等数据，不能按书名回查，
  /// 因为不同书源可能存在同名书籍。
  Future<int> addBook(BookEntity book) async {
    var laconic = DatabaseService.instance.laconic;
    var json = book.toJson();
    json.remove('id');
    return await laconic.table('books').insertGetId(json);
  }

  Future<bool> checkIsInShelf(int id) async {
    var laconic = DatabaseService.instance.laconic;
    var count = await laconic.table('books').where('id', id).count();
    return count > 0;
  }

  Future<void> destroyBook(int id) async {
    var laconic = DatabaseService.instance.laconic;
    await laconic.table('books').where('id', id).delete();
  }

  /// 在书架中查找与 [book] 对应的已有书籍。
  ///
  /// 优先按主键匹配；未入库的新书按「书名 + 书源」匹配，避免把不同书源的
  /// 同名书误认为同一本；书源未知时回退到「书名 + URL」。
  Future<BookEntity?> findBook(BookEntity book) async {
    if (book.id > 0 && await checkIsInShelf(book.id)) {
      return getBook(book.id);
    }
    if (book.name.trim().isEmpty) return null;
    var laconic = DatabaseService.instance.laconic;
    if (book.sourceId > 0) {
      var rows = await laconic
          .table('books')
          .where('name', book.name)
          .where('source_id', book.sourceId)
          .get();
      if (rows.isNotEmpty) return BookEntity.fromJson(rows.first.toMap());
      return null;
    }
    if (book.url.trim().isNotEmpty) {
      var rows = await laconic
          .table('books')
          .where('name', book.name)
          .where('url', book.url)
          .get();
      if (rows.isNotEmpty) return BookEntity.fromJson(rows.first.toMap());
    }
    return null;
  }

  Future<BookEntity> getBook(int id) async {
    var laconic = DatabaseService.instance.laconic;
    var book = await laconic.table('books').where('id', id).first();
    return BookEntity.fromJson(book.toMap());
  }

  Future<BookEntity> getBookByName(String name) async {
    var laconic = DatabaseService.instance.laconic;
    var book = await laconic.table('books').where('name', name).first();
    return BookEntity.fromJson(book.toMap());
  }

  Future<List<BookEntity>> getBooks() async {
    var laconic = DatabaseService.instance.laconic;
    var books = await laconic.table('books').get();
    return books.map((book) => BookEntity.fromJson(book.toMap())).toList();
  }

  Future<void> updateBook(BookEntity book) async {
    var laconic = DatabaseService.instance.laconic;
    await laconic.table('books').where('id', book.id).update(book.toJson());
  }

  Future<void> updateIsInShelf(int id, bool isInShelf) async {
    var laconic = DatabaseService.instance.laconic;
    await laconic.table('books').where('id', id).update({
      'is_in_shelf': isInShelf,
    });
  }
}
