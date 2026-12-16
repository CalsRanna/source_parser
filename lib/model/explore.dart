import 'package:source_parser/schema/book.dart';

class ExploreResult {
  String layout;

  String title;
  List<Book> books;
  ExploreResult({
    this.layout = '',
    this.title = '',
    this.books = const [],
  });
}
