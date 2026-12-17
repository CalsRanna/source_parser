import 'package:wick/model/available_source_entity.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/chapter_entity.dart';
import 'package:wick/model/cover_entity.dart';

class InformationEntity {
  BookEntity book;
  List<ChapterEntity> chapters;
  List<AvailableSourceEntity> availableSources;
  List<CoverEntity> covers;

  InformationEntity({
    required this.book,
    required this.chapters,
    required this.availableSources,
    required this.covers,
  });
}
