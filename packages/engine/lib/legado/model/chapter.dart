/// 引擎解析出的章节条目（与 Legado 章节目录字段对应）。
class LegadoChapter {
  String name = '';
  String url = '';
  bool isVip = false;
  bool isPay = false;

  LegadoChapter();

  LegadoChapter copyWith({
    String? name,
    String? url,
    bool? isVip,
    bool? isPay,
  }) {
    return LegadoChapter()
      ..name = name ?? this.name
      ..url = url ?? this.url
      ..isVip = isVip ?? this.isVip
      ..isPay = isPay ?? this.isPay;
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'url': url,
      'is_vip': isVip ? 1 : 0,
      'is_pay': isPay ? 1 : 0,
    };
  }
}
