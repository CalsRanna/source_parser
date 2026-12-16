import 'package:source_parser/schema/book.dart';

class DebugResult {
  String searchRaw;

  List<Book> searchBooks;
  String informationRaw;
  List<Book> informationBook;
  String catalogueRaw;
  List<Chapter> catalogueChapters;
  String contentRaw;
  String contentContent;
  DebugResult({
    this.searchRaw = '',
    this.searchBooks = const <Book>[],
    this.informationRaw = '',
    this.informationBook = const <Book>[],
    this.catalogueRaw = '',
    this.catalogueChapters = const <Chapter>[],
    this.contentRaw = '',
    this.contentContent = '',
  });
}

class DebugResultEntity {
  String title;

  String html;
  String json;
  int length;
  DebugResultEntity({
    this.title = '',
    this.html = '',
    this.json = '',
    this.length = 0,
  });

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'html': html,
      'json': json,
      'length': length,
    };
  }
}
