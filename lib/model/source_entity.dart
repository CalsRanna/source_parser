/// 应用内书源实体（仅 Legado 文本书源）。
///
/// `rawSource` 为权威数据，保存完整的 Legado 书源 JSON；其余字段为便于列表
/// 展示与查询的冗余列，修改时需同步回写 `rawSource`。
class SourceEntity {
  int id = 0;
  String name = '';
  String url = '';
  bool enabled = true;
  bool exploreEnabled = false;
  String comment = '';
  String rawSource = '';

  SourceEntity();

  factory SourceEntity.fromJson(Map<String, dynamic> json) {
    return SourceEntity()
      ..id = _asInt(json['id'])
      ..name = json['name']?.toString() ?? ''
      ..url = json['url']?.toString() ?? ''
      ..enabled = _asBool(json['enabled'], true)
      ..exploreEnabled = _asBool(json['explore_enabled'], false)
      ..comment = json['comment']?.toString() ?? ''
      ..rawSource = json['raw_source']?.toString() ?? '';
  }

  SourceEntity copyWith({
    int? id,
    String? name,
    String? url,
    bool? enabled,
    bool? exploreEnabled,
    String? comment,
    String? rawSource,
  }) {
    return SourceEntity()
      ..id = id ?? this.id
      ..name = name ?? this.name
      ..url = url ?? this.url
      ..enabled = enabled ?? this.enabled
      ..exploreEnabled = exploreEnabled ?? this.exploreEnabled
      ..comment = comment ?? this.comment
      ..rawSource = rawSource ?? this.rawSource;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'url': url,
      'enabled': enabled ? 1 : 0,
      'explore_enabled': exploreEnabled ? 1 : 0,
      'comment': comment,
      'raw_source': rawSource,
    };
  }

  SourceEntity updateWithJson(Map<String, dynamic> map) {
    return copyWith(
      id: map['id'],
      name: map['name']?.toString(),
      url: map['url']?.toString(),
      enabled:
          map.containsKey('enabled') ? _asBool(map['enabled'], enabled) : null,
      exploreEnabled: map.containsKey('explore_enabled')
          ? _asBool(map['explore_enabled'], exploreEnabled)
          : null,
      comment: map['comment']?.toString(),
      rawSource: (map['raw_source'] ?? map['rawSource'])?.toString(),
    );
  }

  static int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static bool _asBool(Object? value, bool fallback) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (normalized == 'true' || normalized == '1') return true;
      if (normalized == 'false' || normalized == '0') return false;
    }
    return fallback;
  }
}
