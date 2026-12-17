class ChapterEntity {
  int id = 0;
  String name = '';
  String url = '';
  int bookId = 0;
  bool isVip = false;
  bool isPay = false;

  ChapterEntity();

  factory ChapterEntity.fromJson(Map<String, dynamic> json) {
    return ChapterEntity()
      ..id = json['id'] ?? 0
      ..name = json['name'] ?? ''
      ..url = json['url'] ?? ''
      ..bookId = json['book_id'] ?? 0
      ..isVip = json['is_vip'] == 1 || json['is_vip'] == true
      ..isPay = json['is_pay'] == 1 || json['is_pay'] == true;
  }

  ChapterEntity copyWith({
    int? id,
    String? name,
    String? url,
    int? bookId,
    bool? isVip,
    bool? isPay,
  }) {
    return ChapterEntity()
      ..id = id ?? this.id
      ..name = name ?? this.name
      ..url = url ?? this.url
      ..bookId = bookId ?? this.bookId
      ..isVip = isVip ?? this.isVip
      ..isPay = isPay ?? this.isPay;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'url': url,
      'book_id': bookId,
      'is_vip': isVip ? 1 : 0,
      'is_pay': isPay ? 1 : 0,
    };
  }
}
