import 'package:wick_engine/legado/model/book.dart';

/// 判断发现分类地址是否包含页码占位符（`{{page}}` 表达式或 `<1,2,3>` 模板）。
bool exploreUrlSupportsPaging(String url) {
  if (url.trim().isEmpty) return false;
  if (RegExp(r'\{\{[^}]*\bpage\b[^}]*\}\}').hasMatch(url)) return true;
  return RegExp(r'<[^<>]+,[^<>]+>').hasMatch(url);
}

/// 发现页分类结果。
class ExploreResult {
  String layout;
  String title;
  List<Book> books;

  /// 分类标识：翻页时用于在书源发现配置中定位同一分类。
  String key;

  /// 是否还能继续加载下一页。
  bool hasMore;

  ExploreResult({
    this.layout = '',
    this.title = '',
    this.books = const [],
    this.key = '',
    this.hasMore = false,
  });
}
