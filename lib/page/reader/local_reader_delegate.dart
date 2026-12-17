import 'dart:typed_data';

import 'package:get_it/get_it.dart';
import 'package:source_parser/component/reader/reader_delegate.dart';
import 'package:source_parser/component/reader/reader_exception.dart';
import 'package:source_parser/config/string_config.dart';
import 'package:source_parser/database/available_source_service.dart';
import 'package:source_parser/database/book_service.dart';
import 'package:source_parser/database/chapter_service.dart';
import 'package:source_parser/database/replacement_service.dart';
import 'package:source_parser/database/source_service.dart';
import 'package:source_parser/legado/legado_source_engine.dart';
import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/model/available_source_entity.dart';
import 'package:source_parser/model/book_entity.dart';
import 'package:source_parser/model/chapter_entity.dart';
import 'package:source_parser/model/source_entity.dart';
import 'package:source_parser/page/home/bookshelf_view/bookshelf_view_model.dart';
import 'package:source_parser/schema/source.dart' as schema;
import 'package:source_parser/util/cache_network.dart';
import 'package:source_parser/util/chapter_cache.dart';
import 'package:source_parser/util/html_parser_plus.dart';
import 'package:source_parser/util/shared_preference_util.dart';

class LocalReaderDelegate extends ReaderDelegate {
  BookEntity book;

  String catalogueUrl = '';
  List<ChapterEntity> chapters = [];
  List<AvailableSourceEntity> availableSources = [];
  SourceEntity source = SourceEntity();

  LegadoBookSource? _cachedLegadoSource;
  String _cachedLegadoRaw = '';

  LocalReaderDelegate({required this.book});

  @override
  int get totalChapterCount => chapters.length;

  @override
  bool get supportsImageReading {
    if (!source.isLegado || source.rawSource.trim().isEmpty) return false;
    try {
      final legadoSource = _legadoSource;
      return source.type == 'image' || legadoSource.bookSourceType == 2;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String> fetchContent(int chapterIndex,
      {bool reacquire = false}) async {
    var chapter = chapters.elementAt(chapterIndex);
    var url = chapter.url;
    var content = await _readCachedContent(url, reacquire: reacquire);
    if (content == null) {
      content = await _fetchRawContent(chapterIndex, reacquire: reacquire);
      await _writeCachedContent(url, content);
    }
    final replaced = await _applyReplacements(content);
    return '${chapter.name}\n\n$replaced';
  }

  /// 抓取未经替换规则处理的原始正文（阅读与预缓存共用）。
  Future<String> _fetchRawContent(int chapterIndex,
      {bool reacquire = false}) async {
    final chapter = chapters.elementAt(chapterIndex);
    if (source.isLegado) {
      final result = await LegadoSourceEngine.instance.getContentResult(
        schema.Source.fromJson(source.toJson()),
        url: chapter.url,
        title: chapter.name,
        bookUrl: book.url,
      );
      final content = result.content;
      if (content.trim().isEmpty) {
        throw ReaderException(
          '${chapter.name}\n\n${StringConfig.emptyContent}',
        );
      }
      return content;
    }
    return fetchNativeContent(chapterIndex, reacquire: reacquire);
  }

  /// 抓取并解析原生（非 Legado）书源的章节正文，供阅读与缓存共用。
  Future<String> fetchNativeContent(int chapterIndex,
      {bool reacquire = false}) async {
    var chapterName = chapters.elementAt(chapterIndex).name;
    var url = chapters.elementAt(chapterIndex).url;
    var seconds = await SharedPreferenceUtil.getTimeout();
    var timeout = Duration(seconds: seconds);
    final network = CachedNetwork(prefix: book.name, timeout: timeout);
    final html = await network.request(
      url,
      charset: source.charset,
      method: source.contentMethod.toUpperCase(),
      reacquire: reacquire,
    );
    final parser = HtmlParser();
    var document = parser.parse(html);
    var content = parser.query(document, source.contentContent);
    if (content.isEmpty) {
      throw ReaderException('$chapterName\n\n${StringConfig.emptyContent}');
    }
    if (source.contentPagination.isNotEmpty) {
      var validation = parser.query(
        document,
        source.contentPaginationValidation,
      );
      var visited = <String>{url};
      while (validation.contains(StringConfig.nextPage)) {
        var nextUrl = parser.query(document, source.contentPagination);
        if (nextUrl.isEmpty) break;
        if (!nextUrl.startsWith('http')) {
          nextUrl = Uri.parse(url).resolve(nextUrl).toString();
        }
        if (!visited.add(nextUrl)) break;
        var nextHtml = await network.request(
          nextUrl,
          charset: source.charset,
          method: source.contentMethod.toUpperCase(),
          reacquire: false,
        );
        document = parser.parse(nextHtml);
        var nextContent = parser.query(document, source.contentContent);
        content = '$content\n$nextContent';
        validation = parser.query(
          document,
          source.contentPaginationValidation,
        );
      }
    }
    return content;
  }

  /// 按书籍的替换规则处理正文（阅读时应用，缓存中保存原始正文）。
  ///
  /// 替换规则读取失败（如数据库不可用）时返回原文，不影响阅读。
  Future<String> _applyReplacements(String content) async {
    try {
      var replacements =
          await ReplacementService().getReplacementsByBookId(book.id);
      for (var replacement in replacements) {
        if (replacement.source.isEmpty) continue;
        content = content.replaceAll(replacement.source, replacement.target);
      }
    } catch (_) {
      return content;
    }
    return content;
  }

  Future<String?> _readCachedContent(String url,
      {bool reacquire = false}) async {
    if (reacquire) return null;
    if (url.trim().isEmpty) return null;
    try {
      final network = ChapterCache.network(book.name);
      final cached = await network.read(ChapterCache.contentKey(url));
      if (cached == null || cached.trim().isEmpty) return null;
      return cached;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCachedContent(String url, String content) async {
    if (url.trim().isEmpty || content.trim().isEmpty) return;
    try {
      await ChapterCache.network(book.name)
          .cache(ChapterCache.contentKey(url), content);
    } catch (_) {
      // 缓存写入失败不影响正常阅读。
    }
  }

  /// 预缓存指定章节：与阅读共用同一份正文缓存（保存未经替换规则处理的原始正文）。
  Future<void> precacheChapter(int chapterIndex,
      {bool reacquire = false}) async {
    final url = chapters.elementAt(chapterIndex).url;
    if (!reacquire && await _readCachedContent(url) != null) return;
    final content = await _fetchRawContent(chapterIndex, reacquire: reacquire);
    await _writeCachedContent(url, content);
  }

  /// 指定章节正文是否已缓存。
  Future<bool> isChapterCached(int chapterIndex) async {
    if (chapterIndex < 0 || chapterIndex >= chapters.length) return false;
    final url = chapters.elementAt(chapterIndex).url;
    if (url.trim().isEmpty) return false;
    return ChapterCache.isCached(book.name, url);
  }

  @override
  Future<List<ReaderImage>> fetchImages(
    int chapterIndex, {
    bool reacquire = false,
  }) async {
    if (!supportsImageReading) return const [];
    final chapter = chapters.elementAt(chapterIndex);
    final entries =
        await LegadoSourceEngine.instance.getChapterImagesFromSource(
      _legadoSource,
      url: chapter.url,
      title: chapter.name,
      bookUrl: book.url,
    );
    return entries
        .map((entry) => ReaderImage(
              url: entry.url,
              requestUrl: entry.requestUrl,
            ))
        .toList();
  }

  @override
  Future<Uint8List> fetchImageBytes(
    int chapterIndex,
    ReaderImage image, {
    bool reacquire = false,
  }) {
    if (!supportsImageReading) {
      throw UnsupportedError('当前阅读源不支持图片章节');
    }
    final chapter = chapters.elementAt(chapterIndex);
    return LegadoSourceEngine.instance.loadContentImage(
      _legadoSource,
      image.requestUrl,
      src: image.url,
      baseUrl: chapter.url,
      reacquire: reacquire,
    );
  }

  @override
  void clearImageCache() {
    LegadoSourceEngine.instance.clearChapterImageCache();
  }

  @override
  String getChapterName(int index) => chapters.elementAt(index).name;

  LegadoBookSource get _legadoSource {
    final raw = source.rawSource;
    final cached = _cachedLegadoSource;
    if (cached != null && _cachedLegadoRaw == raw) return cached;
    final parsed = LegadoSourceEngine.instance.parseEntity(source);
    _cachedLegadoSource = parsed;
    _cachedLegadoRaw = raw;
    return parsed;
  }

  Future<String> getRemoteCatalogueUrl(String url) async {
    if (source.isLegado) {
      final info = await LegadoSourceEngine.instance.getInformation(
        schema.Source.fromJson(source.toJson()),
        url,
      );
      final catalogueUrl = info.catalogueUrl.trim();
      return catalogueUrl.isEmpty ? url : catalogueUrl;
    }
    var network = CachedNetwork(prefix: book.name);
    var html = await network.request(url);
    final parser = HtmlParser();
    var document = parser.parse(html);
    var result = parser.query(document, source.informationCatalogueUrl);
    if (!result.startsWith('http')) {
      result = '${source.url}$result';
    }
    return result;
  }

  Future<List<ChapterEntity>> getRemoteChapters({String? bookUrl}) async {
    if (source.isLegado) {
      final resolvedBookUrl = (bookUrl ?? book.url).trim();
      final stream = LegadoSourceEngine.instance.getChapters(
        schema.Source.fromJson(source.toJson()),
        catalogueUrl,
        bookUrl: resolvedBookUrl.isEmpty ? null : resolvedBookUrl,
      );
      final chapters = await stream.toList();
      return chapters
          .map((chapter) => chapter.copyWith(bookId: book.id))
          .toList();
    }
    var network = CachedNetwork(prefix: book.name);
    var html = await network.request(catalogueUrl);
    final parser = HtmlParser();
    var document = parser.parse(html);
    var preset = parser.query(document, source.cataloguePreset);
    var items = parser.queryNodes(document, source.catalogueChapters);
    List<ChapterEntity> result = [];
    var catalogueUrlRule = source.catalogueUrl;
    catalogueUrlRule = catalogueUrlRule.replaceAll('{{preset}}', preset);
    for (var i = 0; i < items.length; i++) {
      final name = parser.query(items[i], source.catalogueName);
      var chapterUrl = parser.query(items[i], catalogueUrlRule);
      if (!chapterUrl.startsWith('http')) {
        chapterUrl = '${source.url}$chapterUrl';
      }
      final chapter = ChapterEntity();
      chapter.name = name;
      chapter.url = chapterUrl;
      chapter.bookId = book.id;
      result.add(chapter);
    }
    return result;
  }

  @override
  Future<ReaderInitialState> loadInitialState() async {
    catalogueUrl = book.catalogueUrl;
    chapters = await _initChapters();
    availableSources = await _initAvailableSources();
    source = await SourceService().getBookSource(book.sourceId);
    return ReaderInitialState(
      bookName: book.name,
      totalChapterCount: chapters.length,
      initialChapterIndex: book.chapterIndex,
      initialPageIndex: book.pageIndex,
    );
  }

  @override
  Future<void> onLeave() async {
    GetIt.instance.get<BookshelfViewModel>().initSignals();
  }

  // --- 本地特有的辅助方法（供 ViewModel/Page 调用） ---

  Future<List<AvailableSourceEntity>> reloadAvailableSources() async {
    availableSources = await _initAvailableSources();
    return availableSources;
  }

  @override
  Future<void> saveProgress({
    required int chapterIndex,
    required int pageIndex,
  }) async {
    var copiedBook = book.copyWith(
      chapterIndex: chapterIndex,
      pageIndex: pageIndex,
      sourceId: source.id,
    );
    await BookService().updateBook(copiedBook);
  }

  // --- Private helpers ---

  Future<List<AvailableSourceEntity>> _initAvailableSources() async {
    return await AvailableSourceService().getAvailableSources(book.id);
  }

  Future<List<ChapterEntity>> _initChapters() async {
    var chapters = await ChapterService().getChapters(book.id);
    if (chapters.isNotEmpty) return chapters;
    return await getRemoteChapters();
  }
}
