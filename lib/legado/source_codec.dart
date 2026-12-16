import 'dart:convert';

import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/model/source_engine.dart';
import 'package:source_parser/model/source_entity.dart';

/// 书源 JSON 格式识别与读写，同时支持应用自有格式和阅读3（Legado）格式。
class SourceCodec {
  SourceCodec._();

  /// 判断一个 JSON 对象是否为 Legado 书源。
  static bool isLegadoSource(Map<String, dynamic> map) {
    const legadoKeys = [
      'bookSourceUrl',
      'bookSourceName',
      'ruleSearch',
      'ruleExplore',
      'ruleBookInfo',
      'ruleToc',
      'ruleContent',
      'exploreUrl',
    ];
    return legadoKeys.any(map.containsKey);
  }

  /// 解析 JSON 文本（单个对象或数组，允许两种格式混排）。
  static List<SourceEntity> decode(String text) {
    final json = jsonDecode(text);
    final entries = json is List ? json : [json];
    final sources = <SourceEntity>[];
    for (final entry in entries) {
      if (entry is! Map) continue;
      final map = Map<String, dynamic>.from(entry);
      if (isLegadoSource(map)) {
        sources.add(fromLegado(LegadoBookSource.fromJson(map)));
      } else {
        sources.add(SourceEntity.fromJson(map));
      }
    }
    return sources;
  }

  /// Legado 书源转换为应用内部书源实体，原始 JSON 保存在 `rawSource`。
  static SourceEntity fromLegado(LegadoBookSource source) {
    return SourceEntity()
      ..name = source.bookSourceName
      ..url = source.bookSourceUrl
      ..enabled = source.enabled
      ..exploreEnabled = source.enabledExplore
      ..type = _typeFromLegado(source.bookSourceType)
      ..comment = source.bookSourceComment
      ..header = source.header
      ..engine = SourceEngine.legado.value
      ..rawSource = jsonEncode(source.toJson());
  }

  /// 导出书源时，Legado 书源还原为原始 JSON 对象，并同步基本字段。
  static Map<String, dynamic> toLegadoJson(SourceEntity source) {
    Map<String, dynamic>? raw;
    if (source.rawSource.isNotEmpty) {
      try {
        final decoded = jsonDecode(source.rawSource);
        if (decoded is Map) {
          raw = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        // 原始数据损坏时回退到根据公共字段构造。
      }
    }
    raw ??= {};
    raw['bookSourceUrl'] = source.url;
    raw['bookSourceName'] = source.name;
    raw['bookSourceComment'] = source.comment;
    raw['bookSourceType'] =
        raw['bookSourceType'] ?? _legadoTypeFromString(source.type);
    raw['enabled'] = source.enabled;
    raw['enabledExplore'] = source.exploreEnabled;
    raw['header'] = source.header;
    if (raw['searchUrl'] == null && source.searchUrl.isNotEmpty) {
      raw['searchUrl'] = source.searchUrl;
    }
    return raw;
  }

  /// 导出整个书源列表，每条按各自的格式输出。
  static List<Map<String, dynamic>> encode(List<SourceEntity> sources) {
    return sources.map((source) {
      if (source.isLegado) {
        return toLegadoJson(source);
      }
      final map = source.toJson();
      map.remove('id');
      map.remove('engine');
      map.remove('raw_source');
      return map;
    }).toList();
  }

  /// 判断两个书源是否为同一书源：
  /// Legado 书源以 `bookSourceUrl` 为唯一键，自有书源沿用名称 + 网址。
  static bool isSameSource(SourceEntity a, SourceEntity b) {
    if (a.isLegado || b.isLegado) {
      return a.isLegado && b.isLegado && a.url == b.url;
    }
    return a.name == b.name && a.url == b.url;
  }

  static String _typeFromLegado(int type) {
    return switch (type) {
      1 => 'audio',
      2 => 'image',
      3 => 'file',
      _ => 'book',
    };
  }

  static int _legadoTypeFromString(String type) {
    return switch (type) {
      'audio' => 1,
      'image' => 2,
      'file' => 3,
      _ => 0,
    };
  }
}
