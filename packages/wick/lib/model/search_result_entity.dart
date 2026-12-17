import 'package:wick/model/available_source_entity.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/cover_entity.dart';

class SearchResultEntity {
  BookEntity book;
  List<AvailableSourceEntity> availableSources;
  List<CoverEntity> covers;

  SearchResultEntity({
    required this.book,
    required this.availableSources,
    required this.covers,
  });
}
