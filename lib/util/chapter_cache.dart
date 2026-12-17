import 'dart:io';

import 'package:source_parser/util/cache_network.dart';

/// 章节正文缓存的读写工具。
///
/// 与 [CachedNetwork] 共用「书籍名」前缀目录，因此清除缓存时会被一并清理。
/// 缓存键带独立前缀，避免与原始的 HTML 缓存（直接以 URL 为键）冲突。
class ChapterCache {
  static const keyPrefix = 'chapter-content:';

  const ChapterCache._();

  static String contentKey(String url) => '$keyPrefix$url';

  static CachedNetwork network(String bookName, {Directory? cacheDirectory}) {
    return CachedNetwork(prefix: bookName, cacheDirectory: cacheDirectory);
  }

  /// 章节正文是否已缓存。
  static Future<bool> isCached(
    String bookName,
    String url, {
    Directory? cacheDirectory,
  }) async {
    if (url.trim().isEmpty) return false;
    try {
      final network = ChapterCache.network(
        bookName,
        cacheDirectory: cacheDirectory,
      );
      return await network.check(contentKey(url));
    } catch (_) {
      return false;
    }
  }
}
