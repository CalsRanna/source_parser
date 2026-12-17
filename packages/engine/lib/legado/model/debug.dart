/// 书源调试单个阶段的结果（搜索 / 详情 / 目录 / 正文）。
class DebugResultEntity {
  String title;
  String html;
  String json;
  int length;

  DebugResultEntity({
    this.title = '',
    this.html = '',
    this.json = '',
    this.length = 0,
  });

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'html': html,
      'json': json,
      'length': length,
    };
  }
}
