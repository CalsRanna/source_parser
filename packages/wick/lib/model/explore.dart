import 'package:wick_engine/legado/model/explore.dart'
    show ExploreResult;

export 'package:wick_engine/legado/model/explore.dart'
    show ExploreResult, exploreUrlSupportsPaging;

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

/// 按非空分类数量分配发现页布局，与云书海一致：
/// 首个分类为横幅轮播，其后 card / grid 交替。
void assignExploreLayouts(List<ExploreResult> results) {
  var count = 0;
  for (final result in results) {
    if (result.books.isEmpty) continue;
    result.layout = count == 0 ? 'banner' : (count.isOdd ? 'card' : 'grid');
    count++;
  }
}
