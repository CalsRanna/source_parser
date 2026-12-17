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
import 'package:source_parser/model/available_source_entity.dart';
import 'package:source_parser/model/book_entity.dart';
import 'package:source_parser/model/chapter_entity.dart';
import 'package:source_parser/model/source_entity.dart';
import 'package:source_parser/page/home/bookshelf_view/bookshelf_view_model.dart';
import 'package:source_parser/schema/source.dart' as schema;
import 'package:source_parser/util/chapter_cache.dart';

class LocalReaderDelegate extends ReaderDelegate {
  BookEntity book;

  String catalogueUrl = '';
  List<ChapterEntity> chapters = [];
  List<AvailableSourceEntity> availableSources = [];
  SourceEntity source = SourceEntity();

  LocalReaderDelegate({required this.book});

  @override
  int get totalChapterCount => chapters.length;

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
  String getChapterName(int index) => chapters.elementAt(index).name;

  Future<String> getRemoteCatalogueUrl(String url) async {
    final info = await LegadoSourceEngine.instance.getInformation(
      schema.Source.fromJson(source.toJson()),
      url,
    );
    final catalogueUrl = info.catalogueUrl.trim();
    return catalogueUrl.isEmpty ? url : catalogueUrl;
  }

  Future<List<ChapterEntity>> getRemoteChapters({String? bookUrl}) async {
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
