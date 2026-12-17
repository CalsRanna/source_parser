import 'package:source_parser/schema/book.dart';

/// 判断发现分类地址是否包含页码占位符（`{{page}}` 表达式或 `<1,2,3>` 模板）。
bool exploreUrlSupportsPaging(String url) {
  if (url.trim().isEmpty) return false;
  if (RegExp(r'\{\{[^}]*\bpage\b[^}]*\}\}').hasMatch(url)) return true;
  return RegExp(r'<[^<>]+,[^<>]+>').hasMatch(url);
}

/// 将发现地址中的页码占位符替换为指定页码。
///
/// 支持 Legado 的 `{{page}}`（及 `page-1`、`page+1`、`searchPage` 表达式）
/// 与 `<1,2,3>` 页码模板；未匹配的表达式保持原样。
String applyExplorePage(String url, int page) {
  var result = url;
  if (result.contains('{{') && result.contains('}}')) {
    result = result.replaceAllMapped(RegExp(r'\{\{(.*?)\}\}'), (match) {
      final expression = match.group(1)?.trim() ?? '';
      if (expression == 'page' || expression == 'searchPage') {
        return '$page';
      }
      if (expression == 'page-1') return '${page - 1}';
      if (expression == 'page+1') return '${page + 1}';
      return match.group(0) ?? '';
    });
  }
  final pagePattern = RegExp(r'<([^<>]+)>');
  result = result.replaceAllMapped(pagePattern, (match) {
    final pages = (match.group(1) ?? '').split(',');
    if (pages.length < 2) return match.group(0) ?? '';
    final index = page < pages.length ? page - 1 : pages.length - 1;
    return pages[index].trim();
  });
  return result;
}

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
