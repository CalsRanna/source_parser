import 'package:signals/signals.dart';
import 'package:source_parser/model/explore.dart';
import 'package:source_parser/schema/book.dart';

/// 发现分类“更多”列表页的视图模型，负责按页加载后续书籍。
class ExploreListViewModel {
  final books = signal<List<Book>>([]);
  final loadingMore = signal(false);
  final hasMore = signal(false);

  /// 当前已展示到的页码（初始数据为第 1 页）。
  int currentPage = 1;

  String _categoryKey = '';
  Future<List<Book>> Function(String key, int page)? _loader;

  void init({
    required List<Book> books,
    required String categoryKey,
    Future<List<Book>> Function(String key, int page)? loader,
  }) {
    this.books.value = List.of(books);
    _categoryKey = categoryKey;
    _loader = loader;
    currentPage = 1;
    loadingMore.value = false;
    hasMore.value = books.isNotEmpty && exploreUrlSupportsPaging(categoryKey);
  }

  /// 重新加载第一页，返回是否成功。
  Future<bool> reload() async {
    final loader = _loader;
    if (loader == null || _categoryKey.isEmpty) return false;
    loadingMore.value = true;
    try {
      final firstPage = await loader(_categoryKey, 1);
      if (firstPage.isEmpty) return false;
      books.value = List.of(firstPage);
      currentPage = 1;
      hasMore.value = hasMore.value || exploreUrlSupportsPaging(_categoryKey);
      return true;
    } catch (_) {
      return false;
    } finally {
      loadingMore.value = false;
    }
  }

  /// 加载下一页，返回是否仍有更多数据。
  Future<bool> loadMore() async {
    final loader = _loader;
    if (loader == null || _categoryKey.isEmpty) return false;
    if (!hasMore.value || loadingMore.value) return hasMore.value;
    final nextPage = currentPage + 1;
    loadingMore.value = true;
    try {
      final incoming = await loader(_categoryKey, nextPage);
      final seen = books.value.map((book) => book.url).toSet();
      var added = 0;
      final next = List.of(books.value);
      for (final book in incoming) {
        if (seen.add(book.url)) {
          next.add(book);
          added++;
        }
      }
      if (added == 0) {
        hasMore.value = false;
      } else {
        currentPage = nextPage;
        books.value = next;
        hasMore.value = true;
      }
      return hasMore.value;
    } catch (_) {
      return hasMore.value;
    } finally {
      loadingMore.value = false;
    }
  }
}
