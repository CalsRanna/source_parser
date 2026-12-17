import 'dart:convert';

import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/model/source_entity.dart';

/// Legado 书源 JSON 读写。
///
/// 仅支持阅读3（Legado）书源格式，且只接受文本书源（`bookSourceType == 0`）。
class SourceCodec {
  SourceCodec._();

  /// 解析 JSON 文本（单个对象或数组）。
  ///
  /// 非 Legado 书源格式直接抛出 [FormatException]；非文本书源
  /// （`bookSourceType != 0`）会被忽略。
  static List<SourceEntity> decode(String text) {
    final json = jsonDecode(text);
    final entries = json is List ? json : [json];
    final sources = <SourceEntity>[];
    for (final entry in entries) {
      if (entry is! Map) continue;
      final map = Map<String, dynamic>.from(entry);
      if (!isLegadoSource(map)) {
        throw const FormatException('仅支持阅读3（Legado）书源格式');
      }
      final legado = LegadoBookSource.fromJson(map);
      if (legado.bookSourceType != 0) continue;
      sources.add(fromLegado(legado));
    }
    return sources;
  }

  /// 导出整个书源列表，按 Legado 格式输出。
  static List<Map<String, dynamic>> encode(List<SourceEntity> sources) {
    return sources.map(toLegadoJson).toList();
  }

  /// Legado 书源转换为应用内部书源实体，原始 JSON 保存在 `rawSource`。
  static SourceEntity fromLegado(LegadoBookSource source) {
    final json = source.toJson();
    return SourceEntity()
      ..name = source.bookSourceName
      ..url = source.bookSourceUrl
      ..enabled = source.enabled
      ..exploreEnabled = source.enabledExplore
      ..comment = source.bookSourceComment
      ..rawSource = jsonEncode(json);
  }

  /// 解析书源完整 JSON 文本，格式非法时返回 null。
  static Map<String, dynamic>? tryDecodeRaw(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      // 非法 JSON。
    }
    return null;
  }

  /// 在 `rawSource` 上应用字段修改并回填冗余列（`rawSource` 为权威数据）。
  static SourceEntity updateRawSource(
    SourceEntity source,
    Map<String, dynamic> changes,
  ) {
    final raw = _decodeRaw(source) ?? <String, dynamic>{};
    raw.addAll(changes);
    final updated = fromLegado(LegadoBookSource.fromJson(raw));
    updated.id = source.id;
    return updated;
  }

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

  /// 判断两个书源是否为同一书源：Legado 书源以 `bookSourceUrl` 为唯一键。
  static bool isSameSource(SourceEntity a, SourceEntity b) {
    return a.url == b.url;
  }

  /// 导出书源时还原为原始 JSON 对象。
  static Map<String, dynamic> toLegadoJson(SourceEntity source) {
    return _decodeRaw(source) ?? <String, dynamic>{};
  }

  static Map<String, dynamic>? _decodeRaw(SourceEntity source) {
    if (source.rawSource.isEmpty) return null;
    try {
      final decoded = jsonDecode(source.rawSource);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      // 原始数据损坏时返回 null，由调用方回退。
    }
    return null;
  }
}
