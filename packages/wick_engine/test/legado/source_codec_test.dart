import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wick_engine/legado/model/book_source.dart';
import 'package:wick_engine/legado/model/source.dart';
import 'package:wick_engine/legado/source_codec.dart';

void main() {
  group('SourceCodec.decode', () {
    test('识别并导入 Legado 书源数组', () {
      final text = jsonEncode([legadoSourceJson()]);
      final sources = SourceCodec.decode(text);

      expect(sources, hasLength(1));
      final source = sources.single;
      expect(source.name, '示例书源');
      expect(source.url, 'https://example.com');
      expect(source.enabled, isTrue);
      expect(source.exploreEnabled, isTrue);
      expect(source.comment, '备注');
      expect(source.rawSource, isNotEmpty);
    });

    test('识别单个 Legado 书源对象', () {
      final sources = SourceCodec.decode(jsonEncode(legadoSourceJson()));
      expect(sources, hasLength(1));
    });

    test('非 Legado 书源格式导入时抛出异常', () {
      final text = jsonEncode([
        {
          'name': '自有书源',
          'url': 'https://native.example.com',
          'enabled': 1,
          'search_url': '/s?q={{credential}}',
          'search_books': '//div[@class="item"]',
        },
      ]);
      expect(() => SourceCodec.decode(text), throwsA(isA<FormatException>()));
    });

    test('非文本书源（bookSourceType != 0）被忽略', () {
      final text = jsonEncode([
        legadoSourceJson(),
        legadoSourceJson(url: 'https://img.example', name: '图片源')
          ..['bookSourceType'] = 2,
      ]);
      final sources = SourceCodec.decode(text);
      expect(sources, hasLength(1));
      expect(sources.single.url, 'https://example.com');
    });

    test('从数据库行反序列化时保留 rawSource', () {
      final original = SourceCodec.decode(
        jsonEncode(legadoSourceJson()),
      ).single;
      final row = original.toJson()..remove('id');
      final restored = Source.fromJson(row);
      expect(restored.rawSource, original.rawSource);
    });
  });

  group('SourceCodec.encode', () {
    test('Legado 书源导出后保留原始规则与未知字段', () {
      final originalMap = legadoSourceJson();
      final source = SourceCodec.decode(jsonEncode([originalMap])).single;
      final exported = SourceCodec.encode([source]).single;

      expect(exported['bookSourceUrl'], originalMap['bookSourceUrl']);
      expect(exported['bookSourceName'], originalMap['bookSourceName']);
      expect(exported['ruleSearch'], originalMap['ruleSearch']);
      expect(exported['ruleToc'], originalMap['ruleToc']);
      expect(exported['ruleContent'], originalMap['ruleContent']);
      expect(exported['unknownFutureField'], {'nested': true});
      expect(exported['exploreUrl'], '分类::/category');
      expect(exported.containsKey('engine'), isFalse);
      expect(exported.containsKey('raw_source'), isFalse);
    });

    test('updateRawSource 以 rawSource 为准同步冗余列', () {
      final source = SourceCodec.decode(
        jsonEncode([legadoSourceJson()]),
      ).single;
      final updated = SourceCodec.updateRawSource(source, {
        'bookSourceName': '改名',
        'enabled': false,
        'enabledExplore': false,
      });
      expect(updated.name, '改名');
      expect(updated.enabled, isFalse);
      expect(updated.exploreEnabled, isFalse);
      expect(updated.id, 0);
      final exported = SourceCodec.encode([updated]).single;
      expect(exported['bookSourceName'], '改名');
      expect(exported['enabled'], isFalse);
      expect(exported['enabledExplore'], isFalse);
    });
  });

  group('SourceCodec.isSameSource', () {
    test('按 bookSourceUrl 判重，忽略名称差异', () {
      final a = SourceCodec.decode(jsonEncode([legadoSourceJson()])).single;
      final b = SourceCodec.decode(
        jsonEncode([legadoSourceJson(name: '另一个名字')]),
      ).single;
      expect(SourceCodec.isSameSource(a, b), isTrue);
    });

    test('URL 不同则不是同一书源', () {
      final a = SourceCodec.decode(jsonEncode([legadoSourceJson()])).single;
      final b = SourceCodec.decode(
        jsonEncode([legadoSourceJson(url: 'https://other.example.com')]),
      ).single;
      expect(SourceCodec.isSameSource(a, b), isFalse);
    });
  });

  group('LegadoBookSource', () {
    test('解析常用字段与规则对象', () {
      final source = LegadoBookSource.fromJson(
        legadoSourceJson().cast<String, dynamic>(),
      );
      expect(source.bookSourceName, '示例书源');
      expect(source.bookSourceGroup, '测试');
      expect(source.enabledCookieJar, isTrue);
      expect(source.ruleSearch.bookList, 'class.book@js:result');
      expect(source.ruleToc.chapterList, 'id.list@tag.li');
      expect(source.ruleContent.content, 'id.content@html');
      expect(source.ruleBookInfo.name, 'h1@text');
      expect(source.extra['unknownFutureField'], {'nested': true});
    });

    test('容错解析布尔与数字字符串', () {
      final source = LegadoBookSource.fromJson({
        'bookSourceUrl': 'u',
        'bookSourceName': 'n',
        'enabled': 'false',
        'enabledExplore': 1,
        'bookSourceType': '2',
      });
      expect(source.enabled, isFalse);
      expect(source.enabledExplore, isTrue);
      expect(source.bookSourceType, 2);
    });

    test('校验关键字优先取 ruleSearch.checkKeyWord', () {
      final source = LegadoBookSource.fromJson({
        'bookSourceUrl': 'u',
        'bookSourceName': 'n',
        'ruleSearch': {'checkKeyWord': '诡秘'},
      });
      expect(source.getCheckKeyword('都市'), '诡秘');
    });

    test('checkKeyWord 为空或为无效值时回退到默认关键字', () {
      final cases = [
        '',
        '   ',
        'https://example.com/book/1',
        'a::b',
        'a++b',
        'a--b',
      ];
      for (final value in cases) {
        final source = LegadoBookSource.fromJson({
          'bookSourceUrl': 'u',
          'bookSourceName': 'n',
          'ruleSearch': {'checkKeyWord': value},
        });
        expect(
          source.getCheckKeyword('都市'),
          '都市',
          reason: 'checkKeyWord="$value"',
        );
      }
    });
  });
}

Map<String, dynamic> legadoSourceJson({
  String url = 'https://example.com',
  String name = '示例书源',
}) {
  return {
    'bookSourceUrl': url,
    'bookSourceName': name,
    'bookSourceGroup': '测试',
    'bookSourceType': 0,
    'bookSourceComment': '备注',
    'enabled': true,
    'enabledExplore': true,
    'header': '{"User-Agent":"Mozilla"}',
    'searchUrl': '/search?key={{key}}',
    'exploreUrl': '分类::/category',
    'ruleSearch': {
      'bookList': 'class.book@js:result',
      'name': 'tag.a@text',
      'author': 'tag.p@text',
    },
    'ruleBookInfo': {'init': '', 'name': 'h1@text'},
    'ruleToc': {'chapterList': 'id.list@tag.li'},
    'ruleContent': {'content': 'id.content@html'},
    'unknownFutureField': {'nested': true},
  };
}
