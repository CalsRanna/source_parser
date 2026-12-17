import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/legado/source_codec.dart';
import 'package:source_parser/model/source_engine.dart';
import 'package:source_parser/model/source_entity.dart';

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
      expect(source.header, '{"User-Agent":"Mozilla"}');
      expect(source.type, 'book');
      expect(source.engine, SourceEngine.legado.value);
      expect(source.isLegado, isTrue);
      expect(source.rawSource, isNotEmpty);
    });

    test('识别单个 Legado 书源对象', () {
      final sources = SourceCodec.decode(jsonEncode(legadoSourceJson()));
      expect(sources, hasLength(1));
      expect(sources.single.isLegado, isTrue);
    });

    test('仍然兼容自有格式书源', () {
      final text = jsonEncode([
        {
          'name': '自有书源',
          'url': 'https://native.example.com',
          'enabled': 1,
          'search_url': '/s?q={{credential}}',
          'search_books': '//div[@class="item"]',
        },
      ]);
      final sources = SourceCodec.decode(text);

      expect(sources, hasLength(1));
      final source = sources.single;
      expect(source.isLegado, isFalse);
      expect(source.engine, SourceEngine.native.value);
      expect(source.name, '自有书源');
      expect(source.searchUrl, '/s?q={{credential}}');
      expect(source.rawSource, isEmpty);
    });

    test('支持 Legado 与自有格式混排', () {
      final text = jsonEncode([
        legadoSourceJson(),
        {'name': '自有书源', 'url': 'https://native.example.com'},
      ]);
      final sources = SourceCodec.decode(text);
      expect(sources, hasLength(2));
      expect(sources[0].isLegado, isTrue);
      expect(sources[1].isLegado, isFalse);
    });

    test('从数据库行反序列化时保留 engine 与 rawSource', () {
      final original =
          SourceCodec.decode(jsonEncode(legadoSourceJson())).single;
      final row = original.toJson()..remove('id');
      final restored = SourceEntity.fromJson(row);
      expect(restored.isLegado, isTrue);
      expect(restored.rawSource, original.rawSource);
    });

    test('旧数据缺少 engine 字段时默认为自有引擎', () {
      final source = SourceEntity.fromJson({'name': '旧书源', 'url': 'u'});
      expect(source.engine, SourceEngine.native.value);
      expect(source.rawSource, isEmpty);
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

    test('Legado 书源导出时同步名称、启用状态等基本字段', () {
      final source = SourceCodec.decode(jsonEncode([legadoSourceJson()]))
          .single
          .copyWith(name: '改名', enabled: false, exploreEnabled: false);
      final exported = SourceCodec.encode([source]).single;
      expect(exported['bookSourceName'], '改名');
      expect(exported['enabled'], isFalse);
      expect(exported['enabledExplore'], isFalse);
    });

    test('自有书源导出格式保持原有结构', () {
      final source = SourceEntity()
        ..name = '自有'
        ..url = 'https://native.example.com'
        ..searchUrl = '/s?q={{credential}}';
      final exported = SourceCodec.encode([source]).single;
      expect(exported['name'], '自有');
      expect(exported['url'], 'https://native.example.com');
      expect(exported['search_url'], '/s?q={{credential}}');
      expect(exported.containsKey('id'), isFalse);
      expect(exported.containsKey('engine'), isFalse);
      expect(exported.containsKey('raw_source'), isFalse);
    });

    test('rawSource 缺失时根据公共字段回退生成 Legado JSON', () {
      final source = SourceEntity()
        ..name = '手工书源'
        ..url = 'https://manual.example.com'
        ..engine = SourceEngine.legado.value;
      final exported = SourceCodec.encode([source]).single;
      expect(exported['bookSourceUrl'], 'https://manual.example.com');
      expect(exported['bookSourceName'], '手工书源');
      expect(exported['bookSourceType'], 0);
    });
  });

  group('SourceCodec.isSameSource', () {
    test('Legado 书源按 bookSourceUrl 判重，忽略名称差异', () {
      final a = SourceCodec.decode(jsonEncode([legadoSourceJson()])).single;
      final b = SourceCodec.decode(
        jsonEncode([legadoSourceJson(name: '另一个名字')]),
      ).single;
      expect(SourceCodec.isSameSource(a, b), isTrue);
    });

    test('Legado 书源 URL 不同则不是同一书源', () {
      final a = SourceCodec.decode(jsonEncode([legadoSourceJson()])).single;
      final b = SourceCodec.decode(
        jsonEncode([legadoSourceJson(url: 'https://other.example.com')]),
      ).single;
      expect(SourceCodec.isSameSource(a, b), isFalse);
    });

    test('自有书源仍按名称 + 网址判重', () {
      SourceEntity native(String name, String url) => SourceEntity()
        ..name = name
        ..url = url;
      expect(
        SourceCodec.isSameSource(native('a', 'u'), native('a', 'u')),
        isTrue,
      );
      expect(
        SourceCodec.isSameSource(native('a', 'u'), native('b', 'u')),
        isFalse,
      );
    });

    test('Legado 与自有书源不视为同一书源', () {
      final legado =
          SourceCodec.decode(jsonEncode([legadoSourceJson()])).single;
      final native = SourceEntity()
        ..name = '示例书源'
        ..url = 'https://example.com';
      expect(SourceCodec.isSameSource(legado, native), isFalse);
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
      expect(SourceCodec.fromLegado(source).type, 'image');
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
      final cases = ['', '   ', 'https://example.com/book/1', 'a::b', 'a++b', 'a--b'];
      for (final value in cases) {
        final source = LegadoBookSource.fromJson({
          'bookSourceUrl': 'u',
          'bookSourceName': 'n',
          'ruleSearch': {'checkKeyWord': value},
        });
        expect(source.getCheckKeyword('都市'), '都市', reason: 'checkKeyWord="$value"');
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
