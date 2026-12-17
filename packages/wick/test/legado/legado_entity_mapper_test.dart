import 'package:flutter_test/flutter_test.dart';
import 'package:wick/legado/flow/legado_entity_mapper.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/schema/book.dart';

void main() {
  group('实体映射', () {
    test('Book 映射为 BookEntity / AvailableSourceEntity / CoverEntity', () {
      final baseUrl = 'http://127.0.0.1:1';
      final book = Book()
        ..name = '斗破苍穹'
        ..author = '天蚕土豆'
        ..category = '玄幻'
        ..cover = '$baseUrl/cover.jpg'
        ..introduction = '简介'
        ..latestChapter = '第一章'
        ..words = '12万字'
        ..url = '$baseUrl/book/1'
        ..catalogueUrl = '$baseUrl/toc/1';

      final entity = LegadoEntityMapper.toBookEntity(book, sourceId: 5);
      expect(entity.name, '斗破苍穹');
      expect(entity.author, '天蚕土豆');
      expect(entity.cover, '$baseUrl/cover.jpg');
      expect(entity.catalogueUrl, '$baseUrl/toc/1');
      expect(entity.sourceId, 5);

      final source = SourceEntity()
        ..id = 5
        ..name = '测试源'
        ..url = baseUrl;
      final available = LegadoEntityMapper.toAvailableSource(book, source);
      expect(available.sourceId, 5);
      expect(available.name, '测试源');
      expect(available.url, '$baseUrl/book/1');
      expect(available.latestChapter, '第一章');

      final cover = LegadoEntityMapper.toCover(book);
      expect(cover.url, '$baseUrl/cover.jpg');
    });
  });
}
