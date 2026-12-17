import 'dart:convert';

import 'package:source_parser/legado/flow/legado_flow_format.dart';
import 'package:source_parser/legado/flow/legado_image.dart';
import 'package:source_parser/legado/js/legado_js_crypto.dart';
import 'package:source_parser/legado/legado_source_engine.dart';
import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/legado/net/legado_http_client.dart';
import 'package:source_parser/legado/rule/analyze_rule.dart';
import 'package:source_parser/model/chapter_entity.dart';
import 'package:source_parser/model/explore.dart';
import 'package:source_parser/schema/book.dart';

/// 发现页分类。
class LegadoExploreCategory {
  final String title;

  final String url;
  final String layout;
  const LegadoExploreCategory({
    required this.title,
    required this.url,
    this.layout = 'grid',
  });
}

/// 正文解析结果：包含正文内容与通过 `ruleContent.title` 解析出的章节标题。
class LegadoContentResult {
  final String title;
  final String content;

  /// 正文页最终响应地址（用于补全图片等相对地址）。
  final String baseUrl;

  const LegadoContentResult({
    required this.title,
    required this.content,
    this.baseUrl = '',
  });
}

/// Legado 书源流程编排（搜索、发现、详情、目录、正文）。
///
/// 负责组合请求层（[AnalyzeUrl] + [LegadoHttpClient]）、规则引擎
/// （[AnalyzeRule]）与 JS 重放，把解析结果映射到应用内部的 [Book] /
/// [ChapterEntity] 模型。
class LegadoFlowRunner {
  final LegadoSourceEngine engine;

  final LegadoBookSource source;
  final int sourceId;
  final Map<String, Object?> _sourceBindings;
  Map<String, Object?> _bookBindings = <String, Object?>{};

  Map<String, Object?> _chapterBindings = <String, Object?>{};
  LegadoFlowRunner({
    required this.engine,
    required this.source,
    this.sourceId = 0,
  }) : _sourceBindings = engine.sourceBindingsFor(source);

  bool get _skipHtmlFormat =>
      source.bookSourceType == 1 || source.bookSourceType == 4;

  // ---------------------------------------------------------------------------
  // 发现
  // ---------------------------------------------------------------------------

  Future<List<ExploreResult>> explore({
    int page = 1,
    bool onlyPaging = false,
    LegadoFlowTrace? trace,
  }) async {
    await engine.prepareJsLib(source);
    final categories = await parseExploreCategories(trace: trace);
    final results = <ExploreResult>[];
    for (final category in categories) {
      if (category.url.isEmpty) continue;
      if (onlyPaging && !exploreUrlSupportsPaging(category.url)) continue;
      results.add(await _exploreResult(category, page: page, trace: trace));
    }
    return results;
  }

  /// 加载指定发现分类的某一页书籍（用于“更多”列表翻页）。
  Future<List<Book>> exploreCategory(
    String key, {
    int page = 1,
    LegadoFlowTrace? trace,
  }) async {
    await engine.prepareJsLib(source);
    final categories = await parseExploreCategories(trace: trace);
    LegadoExploreCategory? category;
    for (final item in categories) {
      if (item.url == key) {
        category = item;
        break;
      }
    }
    if (category == null) return const [];
    return _exploreCategory(category, page: page, trace: trace);
  }

  Future<ExploreResult> _exploreResult(
    LegadoExploreCategory category, {
    int page = 1,
    LegadoFlowTrace? trace,
  }) async {
    var books = const <Book>[];
    try {
      books = await _exploreCategory(category, page: page, trace: trace);
    } catch (_) {
      books = const [];
    }
    return ExploreResult(
      layout: category.layout,
      title: category.title,
      books: books,
      key: category.url,
      hasMore: exploreUrlSupportsPaging(category.url) && books.isNotEmpty,
    );
  }

  // ---------------------------------------------------------------------------
  // 详情
  // ---------------------------------------------------------------------------

  Future<Book> getBookInfo(
    String url, {
    LegadoFlowTrace? trace,
  }) async {
    await engine.prepareJsLib(source);
    _bookBindings = _newBookMap(bookUrl: url, tocUrl: '');
    final response = await _fetch(
      urlRule: url,
      baseUrl: source.bookSourceUrl,
      jsBindings: {'book': _bookBindings},
      stage: 'information',
      trace: trace,
    );
    final redirectUrl = response.url.isNotEmpty ? response.url : url;
    return engine.runWithJsReplay(() {
      final rule = _rule(
        response.body,
        redirectUrl,
        extra: {'book': _bookBindings},
      );
      return _analyzeBookInfoSync(
        rule,
        url: url,
        baseUrl: redirectUrl,
      );
    });
  }

  // ---------------------------------------------------------------------------
  // 目录
  // ---------------------------------------------------------------------------

  Future<List<ChapterEntity>> getChapters(
    String url, {
    String? bookUrl,
    LegadoFlowTrace? trace,
  }) async {
    await engine.prepareJsLib(source);
    final trimmedBookUrl = bookUrl?.trim() ?? '';
    if (url.trim().isEmpty && trimmedBookUrl.isNotEmpty) {
      url = trimmedBookUrl;
    }
    final resolvedBookUrl =
        trimmedBookUrl.isNotEmpty ? trimmedBookUrl : url;
    _bookBindings = _newBookMap(bookUrl: resolvedBookUrl, tocUrl: url);
    final tocRule = source.ruleToc;
    final preUpdateJs = tocRule.preUpdateJs.trim();
    if (preUpdateJs.isNotEmpty) {
      await engine.evaluateJs(
        preUpdateJs,
        bindings: {
          'source': _sourceBindings,
          'book': _bookBindings,
          'baseUrl': url,
        },
      );
    }
    var listRule = tocRule.chapterList;
    var reverse = false;
    if (listRule.startsWith('-')) {
      reverse = true;
      listRule = listRule.substring(1);
    }
    if (listRule.startsWith('+')) {
      listRule = listRule.substring(1);
    }

    final chapters = <_ChapterDraft>[];
    final queue = <String>[url];
    final visited = <String>{};
    var pageCount = 0;
    while (queue.isNotEmpty && pageCount < 200) {
      final pageRule = queue.removeAt(0);
      if (!visited.add(pageRule)) continue;
      pageCount++;
      final response = await _fetch(
        urlRule: pageRule,
        baseUrl: source.bookSourceUrl,
        jsBindings: {
          'book': _bookBindings,
          'isFromBookInfo': false,
        },
        stage: 'catalogue',
        trace: trace,
      );
      final redirectUrl = response.url.isNotEmpty ? response.url : pageRule;
      visited.add(redirectUrl);
      final parsed = await engine.runWithJsReplay(
        () => _parseTocPage(
          response.body,
          redirectUrl,
          listRule,
          tocRule,
          bookUrl: resolvedBookUrl,
        ),
      );
      chapters.addAll(parsed.chapters);
      for (final next in parsed.nextUrls) {
        if (next.isEmpty || next == redirectUrl) continue;
        if (!visited.contains(next)) queue.add(next);
      }
    }

    final seen = <String>{};
    var unique = <_ChapterDraft>[];
    for (final chapter in chapters) {
      final key = '${chapter.title}\u0000${chapter.url}';
      if (seen.add(key)) unique.add(chapter);
    }
    if (reverse) {
      unique = unique.reversed.toList();
    }

    final formatJs = tocRule.formatJs.trim();
    final result = <ChapterEntity>[];
    for (var i = 0; i < unique.length; i++) {
      final draft = unique[i];
      var title = draft.title;
      if (formatJs.isNotEmpty) {
        final chapterMap = _newChapterMap(
          title: title,
          url: draft.url,
          bookUrl: resolvedBookUrl,
          baseUrl: draft.baseUrl,
          index: i,
        )
          ..['isVip'] = draft.isVip
          ..['isPay'] = draft.isPay;
        try {
          final formatted = await engine.evaluateJs(
            formatJs,
            bindings: {
              'index': i + 1,
              'chapter': chapterMap,
              'title': title,
              'book': _bookBindings,
              'source': _sourceBindings,
              'baseUrl': draft.baseUrl,
            },
          );
          final text = formatted?.toString() ?? '';
          if (text.isNotEmpty) title = text;
        } catch (_) {
          // 格式化标题失败时保留原标题。
        }
      }
      result.add(ChapterEntity()
        ..name = title
        ..url = draft.url
        ..isVip = draft.isVip
        ..isPay = draft.isPay);
    }
    return result;
  }

  // ---------------------------------------------------------------------------
  // 正文
  // ---------------------------------------------------------------------------

  Future<String> getContent({
    required String url,
    required String title,
    String? bookUrl,
    LegadoFlowTrace? trace,
  }) async {
    final result = await getContentResult(
      url: url,
      title: title,
      bookUrl: bookUrl,
      trace: trace,
    );
    return result.content;
  }

  /// 解析正文并返回正文页标题（`ruleContent.title`）。
  Future<LegadoContentResult> getContentResult({
    required String url,
    required String title,
    String? bookUrl,
    LegadoFlowTrace? trace,
  }) async {
    await engine.prepareJsLib(source);
    final contentRule = source.ruleContent;
    final contentRuleStr = contentRule.content.trim();
    if (contentRuleStr.isEmpty) {
      return LegadoContentResult(title: title, content: url);
    }
    _bookBindings = _newBookMap(bookUrl: bookUrl ?? url, tocUrl: url);
    _chapterBindings = _newChapterMap(
      title: title,
      url: url,
      bookUrl: bookUrl ?? url,
      baseUrl: url,
    );
    final response = await _fetch(
      urlRule: url,
      baseUrl: source.bookSourceUrl,
      jsBindings: {
        'book': _bookBindings,
        'chapter': _chapterBindings,
        'title': title,
        'nextChapterUrl': '',
      },
      stage: 'content',
      trace: trace,
      fallbackWebJs: contentRule.webJs,
      fallbackSourceRegex: contentRule.sourceRegex,
    );
    final firstBase = response.url.isNotEmpty ? response.url : url;
    final firstRule = _contentRule(response.body, firstBase, title);
    var resolvedTitle = title;
    final titleRule = contentRule.title.trim();
    if (titleRule.isNotEmpty) {
      try {
        final parsedTitle = await engine.runWithJsReplay(
          () => firstRule.getString(titleRule),
        );
        final trimmedTitle = parsedTitle.trim();
        if (trimmedTitle.isNotEmpty) resolvedTitle = trimmedTitle;
      } catch (_) {
        // 标题规则失败时保留章节原标题。
      }
    }
    final firstData = await engine.runWithJsReplay(
      () => _extractContent(firstRule, contentRule, getNextPageUrl: true),
    );
    final contentList = <String>[firstData.content];
    final visited = <String>{firstBase, url};
    final nextUrls = firstData.nextUrls;
    if (nextUrls.length == 1) {
      var nextUrl = nextUrls.first;
      var guard = 0;
      while (
          nextUrl.isNotEmpty && !visited.contains(nextUrl) && guard++ < 100) {
        visited.add(nextUrl);
        final pageResponse = await _fetch(
          urlRule: nextUrl,
          baseUrl: source.bookSourceUrl,
          jsBindings: {
            'book': _bookBindings,
            'chapter': _chapterBindings,
            'title': title,
            'nextChapterUrl': '',
            'page': guard + 1,
          },
          stage: 'content',
          trace: trace,
          fallbackWebJs: contentRule.webJs,
          fallbackSourceRegex: contentRule.sourceRegex,
        );
        final pageBase =
            pageResponse.url.isNotEmpty ? pageResponse.url : nextUrl;
        visited.add(pageBase);
        final pageRule = _contentRule(pageResponse.body, pageBase, title);
        final pageData = await engine.runWithJsReplay(
          () => _extractContent(pageRule, contentRule, getNextPageUrl: true),
        );
        contentList.add(pageData.content);
        nextUrl = pageData.nextUrls.isNotEmpty ? pageData.nextUrls.first : '';
      }
    } else if (nextUrls.length > 1) {
      for (final nextUrl in nextUrls) {
        if (visited.contains(nextUrl)) continue;
        visited.add(nextUrl);
        try {
          final pageResponse = await _fetch(
            urlRule: nextUrl,
            baseUrl: source.bookSourceUrl,
            jsBindings: {
              'book': _bookBindings,
              'chapter': _chapterBindings,
              'title': title,
              'nextChapterUrl': '',
            },
            stage: 'content',
            trace: trace,
            fallbackWebJs: contentRule.webJs,
            fallbackSourceRegex: contentRule.sourceRegex,
          );
          final pageBase =
              pageResponse.url.isNotEmpty ? pageResponse.url : nextUrl;
          final pageRule = _contentRule(pageResponse.body, pageBase, title);
          final pageData = await engine.runWithJsReplay(
            () => _extractContent(
              pageRule,
              contentRule,
              getNextPageUrl: false,
            ),
          );
          contentList.add(pageData.content);
        } catch (_) {
          // 忽略并发页解析失败。
        }
      }
    }

    final subContentRule = contentRule['subContent'].trim();
    if (subContentRule.isNotEmpty) {
      try {
        var rawContent = await engine.runWithJsReplay(
          () => firstRule.getString(subContentRule),
        );
        if (!_skipHtmlFormat) {
          final trimmed = rawContent.trim();
          if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
            final subResponse = await _fetch(
              urlRule: trimmed,
              baseUrl: source.bookSourceUrl,
              jsBindings: {
                'book': _bookBindings,
                'chapter': _chapterBindings,
                'title': title,
              },
              stage: 'content',
              trace: trace,
            );
            rawContent = subResponse.body;
          }
          if (rawContent.isNotEmpty) contentList.add(rawContent);
        }
      } catch (_) {
        // 忽略副内容解析错误。
      }
    }

    var contentStr = contentList.join('\n');
    final replaceRegex = contentRule.replaceRegex.trim();
    if (replaceRegex.isNotEmpty) {
      final lines =
          contentStr.split('\n').map((line) => line.trim()).join('\n');
      contentStr = await engine.runWithJsReplay(
        () => firstRule.getString(replaceRegex, content: lines),
      );
      if (!_skipHtmlFormat) {
        contentStr = contentStr.split('\n').map((line) => '　　$line').join('\n');
      }
    }

    contentStr = LegadoFlowFormat.applyImageStyle(
      contentStr,
      contentRule.imageStyle,
    );
    if (!_skipHtmlFormat && contentStr.trim().isEmpty) {
      throw StateError('内容为空');
    }
    return LegadoContentResult(
      title: resolvedTitle,
      content: contentStr,
      baseUrl: firstBase,
    );
  }

  /// 解析图片/漫画书源章节，返回图片地址列表。
  ///
  /// 复用正文流程（含 `nextContentUrl` 多页合并、`replaceRegex` 去重与
  /// `content` 中的 JS 规则），再从正文 HTML / 文本中提取图片地址与请求选项。
  Future<List<LegadoImageEntry>> getChapterImages({
    required String url,
    required String title,
    String? bookUrl,
    LegadoFlowTrace? trace,
  }) async {
    final result = await getContentResult(
      url: url,
      title: title,
      bookUrl: bookUrl,
      trace: trace,
    );
    return LegadoImageExtractor.extract(
      result.content,
      baseUrl: result.baseUrl.isEmpty ? url : result.baseUrl,
    );
  }

  /// 执行当前书源的 `ruleContent.payAction`，返回脚本原始结果。
  Future<Object?> payAction({
    required String url,
    String title = '',
    String? bookUrl,
    Map<String, Object?>? book,
    Map<String, Object?>? chapter,
  }) async {
    await engine.prepareJsLib(source);
    final bookMap = book ??
        (_bookBindings.isNotEmpty
            ? _bookBindings
            : _newBookMap(bookUrl: bookUrl ?? url, tocUrl: url));
    final chapterMap = chapter ??
        _newChapterMap(
          title: title,
          url: url,
          bookUrl: bookUrl ?? url,
          baseUrl: url,
        );
    return engine.runPayAction(
      source,
      baseUrl: url,
      book: bookMap,
      chapter: chapterMap,
      extraBindings: {'title': title},
    );
  }

  /// 执行 `payAction` 并返回是否支付/购买成功。
  Future<bool> payChapter({
    required String url,
    String title = '',
    String? bookUrl,
    Map<String, Object?>? book,
    Map<String, Object?>? chapter,
  }) async {
    final value = await payAction(
      url: url,
      title: title,
      bookUrl: bookUrl,
      book: book,
      chapter: chapter,
    );
    return LegadoFlowFormat.isTrue(value?.toString());
  }

  Future<List<LegadoExploreCategory>> parseExploreCategories({
    LegadoFlowTrace? trace,
  }) async {
    await engine.prepareJsLib(source);
    final raw = source.exploreUrl.trim();
    if (raw.isEmpty) return const [];
    String ruleStr = raw;
    final lower = raw.toLowerCase();
    if (lower.startsWith('@js:') || lower.startsWith('<js>')) {
      String script;
      if (lower.startsWith('@js:')) {
        script = raw.substring(4);
      } else {
        final end = raw.lastIndexOf('<');
        script = raw.substring(4, end > 4 ? end : raw.length);
      }
      final result = await engine.evaluateJs(
        script,
        bindings: {
          'source': _sourceBindings,
          'infoMap': <String, Object?>{},
          'baseUrl': source.bookSourceUrl,
        },
      );
      ruleStr = result?.toString().trim() ?? '';
    }
    if (ruleStr.isEmpty) return const [];
    final categories = <LegadoExploreCategory>[];
    if (ruleStr.startsWith('[')) {
      try {
        final decoded = jsonDecode(ruleStr);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is! Map) continue;
            final type = item['type']?.toString() ?? 'url';
            if (type != 'url') continue;
            final title = item['title']?.toString() ?? '';
            final url = item['url']?.toString() ?? '';
            if (url.isEmpty) continue;
            categories.add(LegadoExploreCategory(
              title: title,
              url: url,
              layout: 'grid',
            ));
          }
          return categories;
        }
      } catch (_) {
        // 非 JSON 格式时按旧版 `标题::链接` 解析。
      }
    }
    for (final part in ruleStr.split(RegExp(r'(&&|\n)+'))) {
      final entry = part.trim();
      if (entry.isEmpty) continue;
      final pieces = entry.split('::');
      final title = pieces.first.trim();
      final url = pieces.length > 1 ? pieces[1].trim() : '';
      if (url.isEmpty) continue;
      categories.add(LegadoExploreCategory(
        title: title,
        url: url,
        layout: 'grid',
      ));
    }
    return categories;
  }

  // ---------------------------------------------------------------------------
  // 搜索
  // ---------------------------------------------------------------------------

  Future<List<Book>> search(
    String key, {
    int page = 1,
    LegadoFlowTrace? trace,
  }) async {
    await engine.prepareJsLib(source);
    final searchUrl = source.searchUrl.trim();
    if (searchUrl.isEmpty) {
      throw StateError('搜索url不能为空');
    }
    _bookBindings = _newBookMap();
    final response = await _fetch(
      urlRule: searchUrl,
      baseUrl: source.bookSourceUrl,
      key: key,
      page: page,
      jsBindings: {
        'key': key,
        'page': page,
        'searchKey': key,
        'searchPage': page,
        'book': _bookBindings,
      },
      stage: 'search',
      trace: trace,
    );
    final baseUrl =
        response.url.isNotEmpty ? response.url : source.bookSourceUrl;
    return engine.runWithJsReplay(
      () => _parseBookList(
        response.body,
        baseUrl,
        search: true,
        key: key,
        page: page,
      ),
    );
  }

  Book _analyzeBookInfoSync(
    AnalyzeRule rule, {
    required String url,
    required String baseUrl,
  }) {
    final infoRule = source.ruleBookInfo;
    if (infoRule.init.trim().isNotEmpty) {
      final element = rule.getElement(infoRule.init);
      if (element != null) {
        rule.setContent(element);
      }
    }
    final book = Book()
      ..url = url
      ..sourceId = sourceId;

    final name = LegadoFlowFormat.formatBookName(
      rule.getString(infoRule.name),
    ).trim();
    if (name.isNotEmpty) book.name = name;
    final author = LegadoFlowFormat.formatBookAuthor(
      rule.getString(infoRule.author),
    );
    if (author.isNotEmpty) book.author = author;
    try {
      final kind = rule.getStringList(infoRule.kind)?.join(',') ?? '';
      if (kind.isNotEmpty) book.category = kind;
    } catch (_) {
      // 忽略分类解析错误。
    }
    try {
      final words = LegadoFlowFormat.wordCountFormat(
        rule.getString(infoRule.wordCount),
      );
      if (words.isNotEmpty) book.words = words;
    } catch (_) {
      // 忽略字数解析错误。
    }
    try {
      final latest = rule.getString(infoRule.lastChapter).trim();
      if (latest.isNotEmpty) book.latestChapter = latest;
    } catch (_) {
      // 忽略最新章节解析错误。
    }
    try {
      final rawIntro = rule.getString(infoRule.intro);
      final trimmed = rawIntro.trimLeft();
      if (trimmed.startsWith('<usehtml>') ||
          trimmed.startsWith('<md>') ||
          trimmed.startsWith('<useweb>')) {
        book.introduction = trimmed;
      } else {
        final intro = LegadoFlowFormat.formatIntro(rawIntro);
        if (intro.isNotEmpty) book.introduction = intro;
      }
    } catch (_) {
      // 忽略简介解析错误。
    }
    try {
      final rawCover = rule.getString(infoRule.coverUrl).trim();
      if (rawCover.isNotEmpty) {
        book.cover = LegadoFlowFormat.absoluteUrl(baseUrl, rawCover);
        book.covers = [book.cover];
        engine.registerCoverSource(book.cover, source);
      }
    } catch (_) {
      // 忽略封面解析错误。
    }
    var tocUrl = '';
    try {
      tocUrl = rule.getString(infoRule.tocUrl, isUrl: true).trim();
    } catch (_) {
      tocUrl = '';
    }
    if (tocUrl.isEmpty) tocUrl = url;
    book.catalogueUrl = tocUrl;
    try {
      final updatedAt = rule.getString(infoRule['updateTime']).trim();
      if (updatedAt.isNotEmpty) book.updatedAt = updatedAt;
    } catch (_) {
      // 忽略更新时间解析错误。
    }
    return book;
  }

  AnalyzeRule _contentRule(String body, String baseUrl, String title) {
    return _rule(
      body,
      baseUrl,
      extra: {
        'book': _bookBindings,
        'chapter': _chapterBindings,
        'title': title,
        'nextChapterUrl': '',
        'isFromBookInfo': false,
      },
    );
  }

  Future<List<Book>> _exploreCategory(
    LegadoExploreCategory category, {
    int page = 1,
    LegadoFlowTrace? trace,
  }) async {
    _bookBindings = _newBookMap();
    final response = await _fetch(
      urlRule: category.url,
      baseUrl: source.bookSourceUrl,
      page: page,
      jsBindings: {
        'page': page,
        'book': _bookBindings,
      },
      stage: 'search',
      trace: trace,
    );
    final baseUrl =
        response.url.isNotEmpty ? response.url : source.bookSourceUrl;
    return engine.runWithJsReplay(
      () => _parseBookList(
        response.body,
        baseUrl,
        search: false,
        page: page,
      ),
    );
  }

  _ContentPageResult _extractContent(
    AnalyzeRule rule,
    LegadoContentRule contentRule, {
    required bool getNextPageUrl,
  }) {
    var content = rule.getString(contentRule.content, unescape: false);
    final nextUrls = <String>[];
    if (getNextPageUrl && contentRule.nextContentUrl.trim().isNotEmpty) {
      final list = rule.getStringList(contentRule.nextContentUrl, isUrl: true);
      if (list != null) nextUrls.addAll(list);
    }
    if (!_skipHtmlFormat) {
      content = LegadoJsCrypto.htmlFormat(content, redirectUrl: rule.baseUrl);
      if (content.contains('&')) {
        content = AnalyzeRule.unescapeHtml4(content);
      }
    }
    return _ContentPageResult(content: content, nextUrls: nextUrls);
  }

  // ---------------------------------------------------------------------------
  // 通用辅助
  // ---------------------------------------------------------------------------

  Future<LegadoResponse> _fetch({
    required String urlRule,
    String baseUrl = '',
    String? key,
    int? page,
    Map<String, String> extraParams = const {},
    Map<String, Object?> jsBindings = const {},
    String? stage,
    LegadoFlowTrace? trace,
    String? fallbackWebJs,
    String? fallbackSourceRegex,
  }) async {
    final analyzeUrl = await engine.runWithJsReplay(
      () => engine.buildRequest(
        source,
        urlRule,
        baseUrl: baseUrl.isEmpty ? source.bookSourceUrl : baseUrl,
        key: key,
        page: page,
        jsRuntime: engine.defaultJsRuntime,
        jsBindings: {
          'source': _sourceBindings,
          'book': _bookBindings,
          'chapter': _chapterBindings,
          ...jsBindings,
        },
        extraParams: extraParams,
      ),
    );
    if (analyzeUrl.useWebView) {
      if ((analyzeUrl.webJs == null || analyzeUrl.webJs!.trim().isEmpty) &&
          fallbackWebJs != null &&
          fallbackWebJs.trim().isNotEmpty) {
        analyzeUrl.webJs = fallbackWebJs;
      }
      if ((analyzeUrl.sourceRegex == null ||
              analyzeUrl.sourceRegex!.trim().isEmpty) &&
          fallbackSourceRegex != null &&
          fallbackSourceRegex.trim().isNotEmpty) {
        analyzeUrl.sourceRegex = fallbackSourceRegex;
      }
    }
    final rawResponse = await engine.httpClient.request(analyzeUrl);
    final response = await engine.applyLoginCheckJs(
      source,
      rawResponse,
      requestUrl: analyzeUrl.requestUrl,
      requestMethod:
          (analyzeUrl.customMethod ?? analyzeUrl.method.name).toUpperCase(),
      bindings: {
        'source': _sourceBindings,
        'book': _bookBindings,
        'chapter': _chapterBindings,
        ...jsBindings,
        if (key != null) 'key': key,
        if (page != null) 'page': page,
        'baseUrl': baseUrl.isEmpty ? source.bookSourceUrl : baseUrl,
      },
    );
    if (stage != null && trace != null) {
      trace.setStage(stage, response.body);
    }
    return response;
  }

  Map<String, Object?> _newBookMap({
    String bookUrl = '',
    String tocUrl = '',
    String name = '',
    String author = '',
    String kind = '',
    String coverUrl = '',
    String intro = '',
    String latestChapterTitle = '',
    String wordCount = '',
  }) {
    return <String, Object?>{
      'bookUrl': bookUrl,
      'tocUrl': tocUrl,
      'origin': source.bookSourceUrl,
      'originName': source.bookSourceName,
      'originOrder': source.customOrder,
      'type': source.bookSourceType,
      'name': name,
      'author': author,
      'kind': kind,
      'customTag': '',
      'coverUrl': coverUrl,
      'customCoverUrl': '',
      'persistedCoverUrl': '',
      'intro': intro,
      'customIntro': '',
      'charset': '',
      'group': 0,
      'latestChapterTitle': latestChapterTitle,
      'latestChapterTime': 0,
      'lastCheckTime': 0,
      'lastCheckCount': 0,
      'totalChapterNum': 0,
      'durChapterTitle': '',
      'durChapterIndex': 0,
      'durChapterPos': 0,
      'durChapterTime': 0,
      'canUpdate': true,
      'order': 0,
      'wordCount': wordCount,
      'variable': '',
      'readConfig': <String, Object?>{
        'useReplaceRule': false,
        'reverseToc': false,
      },
    };
  }

  Map<String, Object?> _newChapterMap({
    String title = '',
    String url = '',
    String bookUrl = '',
    String baseUrl = '',
    int index = 0,
  }) {
    return <String, Object?>{
      'url': url,
      'title': title,
      'baseUrl': baseUrl,
      'bookUrl': bookUrl,
      'index': index,
      'resourceUrl': url,
      'tag': '',
      'start': 0,
      'end': 0,
      'variable': '',
      'isVolume': false,
      'isVip': false,
      'isPay': false,
    };
  }

  // ---------------------------------------------------------------------------
  // 书籍列表解析（搜索 / 发现）
  // ---------------------------------------------------------------------------

  List<Book> _parseBookList(
    String body,
    String baseUrl, {
    required bool search,
    String? key,
    int? page,
  }) {
    final useExploreRule =
        !search && source.ruleExplore.bookList.trim().isNotEmpty;
    final rules = useExploreRule
        ? _BookRuleSet.fromExplore(source.ruleExplore)
        : _BookRuleSet.fromSearch(source.ruleSearch);

    final rule = _rule(
      body,
      baseUrl,
      extra: {
        if (key != null) 'key': key,
        if (page != null) 'page': page,
      },
    );

    if (search && source.bookUrlPattern.trim().isNotEmpty) {
      try {
        if (RegExp(source.bookUrlPattern).hasMatch(baseUrl)) {
          final item = _parseDetailAsBook(rule, body, baseUrl, baseUrl);
          return item == null ? const [] : [item];
        }
      } catch (_) {
        // 非法正则忽略。
      }
    }

    var listRule = rules.bookList;
    var reverse = false;
    if (listRule.startsWith('-')) {
      reverse = true;
      listRule = listRule.substring(1);
    }
    if (listRule.startsWith('+')) {
      listRule = listRule.substring(1);
    }

    final collections = rule.getElements(listRule);
    final books = <Book>[];
    if (collections.isEmpty && source.bookUrlPattern.trim().isEmpty) {
      final item = _parseDetailAsBook(rule, body, baseUrl, baseUrl);
      if (item != null) books.add(item);
      return books;
    }

    for (final item in collections) {
      final book = _parseSearchItem(rule, item, rules, baseUrl);
      if (book != null) books.add(book);
    }
    final seen = <String>{};
    final unique = <Book>[];
    for (final book in books) {
      if (seen.add(book.url)) unique.add(book);
    }
    if (reverse) {
      return unique.reversed.toList();
    }
    return unique;
  }

  /// 列表为空或命中 `bookUrlPattern` 时把当前页面按详情页规则解析。
  Book? _parseDetailAsBook(
    AnalyzeRule listRule,
    String body,
    String baseUrl,
    String bookUrl,
  ) {
    _bookBindings = _newBookMap(bookUrl: bookUrl);
    final infoRule = _rule(
      body,
      baseUrl,
      extra: {'book': _bookBindings},
    );
    final book = _analyzeBookInfoSync(
      infoRule,
      url: bookUrl,
      baseUrl: baseUrl,
    );
    if (book.name.trim().isEmpty) return null;
    _bookBindings['name'] = book.name;
    _bookBindings['author'] = book.author;
    _bookBindings['kind'] = book.category;
    _bookBindings['intro'] = book.introduction;
    _bookBindings['coverUrl'] = book.cover;
    _bookBindings['bookUrl'] = book.url;
    _bookBindings['tocUrl'] = book.catalogueUrl;
    return book;
  }

  Book? _parseSearchItem(
    AnalyzeRule rule,
    Object item,
    _BookRuleSet rules,
    String baseUrl,
  ) {
    rule.setContent(item);
    final bookMap = _newBookMap(bookUrl: baseUrl);
    _bookBindings = bookMap;
    rule.putJsBinding('book', bookMap);

    final name = LegadoFlowFormat.formatBookName(
      rule.getString(rules.name),
    ).trim();
    if (name.isEmpty) return null;
    final author = LegadoFlowFormat.formatBookAuthor(
      rule.getString(rules.author),
    );
    var kind = '';
    try {
      kind = rule.getStringList(rules.kind)?.join(',') ?? '';
    } catch (_) {
      kind = '';
    }
    var words = '';
    try {
      words = LegadoFlowFormat.wordCountFormat(rule.getString(rules.wordCount));
    } catch (_) {
      words = '';
    }
    var latestChapter = '';
    try {
      latestChapter = rule.getString(rules.lastChapter).trim();
    } catch (_) {
      latestChapter = '';
    }
    var intro = '';
    try {
      intro = LegadoFlowFormat.formatIntro(rule.getString(rules.intro));
    } catch (_) {
      intro = '';
    }
    var cover = '';
    try {
      final rawCover = rule.getString(rules.coverUrl).trim();
      if (rawCover.isNotEmpty) {
        cover = LegadoFlowFormat.absoluteUrl(baseUrl, rawCover);
        engine.registerCoverSource(cover, source);
      }
    } catch (_) {
      cover = '';
    }
    var bookUrl = '';
    try {
      bookUrl = rule.getString(rules.bookUrl, isUrl: true).trim();
    } catch (_) {
      bookUrl = '';
    }
    if (bookUrl.isEmpty) bookUrl = baseUrl;
    var updatedAt = '';
    try {
      updatedAt = rule.getString(rules.updateTime).trim();
    } catch (_) {
      updatedAt = '';
    }

    bookMap['name'] = name;
    bookMap['author'] = author;
    bookMap['kind'] = kind;
    bookMap['intro'] = intro;
    bookMap['coverUrl'] = cover;
    bookMap['bookUrl'] = bookUrl;
    bookMap['latestChapterTitle'] = latestChapter;
    bookMap['wordCount'] = words;

    final book = Book()
      ..name = name
      ..author = author
      ..category = kind
      ..cover = cover
      ..covers = cover.isEmpty ? const [] : [cover]
      ..introduction = intro
      ..latestChapter = latestChapter
      ..words = words
      ..updatedAt = updatedAt
      ..url = bookUrl
      ..sourceId = sourceId;
    return book;
  }

  _TocPageResult _parseTocPage(
    String body,
    String baseUrl,
    String listRule,
    LegadoTocRule tocRule, {
    required String bookUrl,
  }) {
    final rule = _rule(
      body,
      baseUrl,
      extra: {
        'book': _bookBindings,
        'isFromBookInfo': false,
      },
    );
    final nextUrls = <String>[];
    if (tocRule.nextTocUrl.trim().isNotEmpty) {
      final list = rule.getStringList(tocRule.nextTocUrl, isUrl: true);
      if (list != null) {
        for (final item in list) {
          if (item.isNotEmpty && item != baseUrl) nextUrls.add(item);
        }
      }
    }
    final elements = rule.getElements(listRule);
    final chapters = <_ChapterDraft>[];
    for (var index = 0; index < elements.length; index++) {
      final item = elements[index];
      rule.setContent(item);
      final chapterMap = _newChapterMap(
        bookUrl: bookUrl,
        baseUrl: baseUrl,
        index: index,
      );
      _chapterBindings = chapterMap;
      rule.putJsBinding('chapter', chapterMap);

      final title = rule.getString(tocRule.chapterName);
      chapterMap['title'] = title;
      var chapterUrl = rule.getString(tocRule.chapterUrl);
      final isVolume = LegadoFlowFormat.isTrue(
        rule.getString(tocRule.isVolume),
      );
      var isVip = false;
      if (tocRule.isVip.trim().isNotEmpty) {
        try {
          isVip = LegadoFlowFormat.isTrue(rule.getString(tocRule.isVip));
        } catch (_) {
          isVip = false;
        }
      }
      var isPay = false;
      if (tocRule.isPay.trim().isNotEmpty) {
        try {
          isPay = LegadoFlowFormat.isTrue(rule.getString(tocRule.isPay));
        } catch (_) {
          isPay = false;
        }
      }
      chapterMap['isVip'] = isVip;
      chapterMap['isPay'] = isPay;
      if (chapterUrl.isEmpty) {
        if (isVolume) {
          chapterUrl = '$title$index';
        } else {
          chapterUrl = baseUrl;
        }
      }
      chapterMap['url'] = chapterUrl;
      if (title.isEmpty) continue;
      final resolvedUrl = LegadoFlowFormat.resolveChapterUrl(
        url: chapterUrl,
        baseUrl: baseUrl,
        title: title,
        isVolume: isVolume,
      );
      chapters.add(_ChapterDraft(
        title: title,
        url: resolvedUrl,
        baseUrl: baseUrl,
        isVip: isVip,
        isPay: isPay,
      ));
    }
    return _TocPageResult(chapters: chapters, nextUrls: nextUrls);
  }

  AnalyzeRule _rule(
    Object? content,
    String baseUrl, {
    Map<String, Object?> extra = const {},
  }) {
    return engine.createAnalyzeRule(
      content: content,
      baseUrl: baseUrl,
      jsRuntime: engine.defaultJsRuntime,
      jsBindings: {
        'source': _sourceBindings,
        'book': _bookBindings,
        'chapter': _chapterBindings,
        ...extra,
      },
    );
  }
}

/// 调试跟踪信息：记录每个阶段首次抓取到的原始响应。
class LegadoFlowTrace {
  String searchHtml = '';
  String informationHtml = '';
  String catalogueHtml = '';
  String contentHtml = '';

  void setStage(String stage, String html) {
    switch (stage) {
      case 'search':
        if (searchHtml.isEmpty) searchHtml = html;
      case 'information':
        if (informationHtml.isEmpty) informationHtml = html;
      case 'catalogue':
        if (catalogueHtml.isEmpty) catalogueHtml = html;
      case 'content':
        if (contentHtml.isEmpty) contentHtml = html;
    }
  }
}

class _BookRuleSet {
  final String bookList;

  final String name;

  final String author;

  final String intro;
  final String kind;
  final String lastChapter;
  final String updateTime;
  final String bookUrl;
  final String coverUrl;
  final String wordCount;
  const _BookRuleSet({
    required this.bookList,
    required this.name,
    required this.author,
    required this.intro,
    required this.kind,
    required this.lastChapter,
    required this.updateTime,
    required this.bookUrl,
    required this.coverUrl,
    required this.wordCount,
  });
  factory _BookRuleSet.fromExplore(LegadoExploreRule rule) {
    return _BookRuleSet(
      bookList: rule.bookList,
      name: rule.name,
      author: rule.author,
      intro: rule.intro,
      kind: rule.kind,
      lastChapter: rule.lastChapter,
      updateTime: rule['updateTime'],
      bookUrl: rule.bookUrl,
      coverUrl: rule.coverUrl,
      wordCount: rule.wordCount,
    );
  }
  factory _BookRuleSet.fromSearch(LegadoSearchRule rule) {
    return _BookRuleSet(
      bookList: rule.bookList,
      name: rule.name,
      author: rule.author,
      intro: rule.intro,
      kind: rule.kind,
      lastChapter: rule.lastChapter,
      updateTime: rule['updateTime'],
      bookUrl: rule.bookUrl,
      coverUrl: rule.coverUrl,
      wordCount: rule.wordCount,
    );
  }
}

class _ChapterDraft {
  final String title;

  final String url;
  final String baseUrl;
  final bool isVip;
  final bool isPay;
  _ChapterDraft({
    required this.title,
    required this.url,
    required this.baseUrl,
    this.isVip = false,
    this.isPay = false,
  });
}

class _ContentPageResult {
  final String content;

  final List<String> nextUrls;
  _ContentPageResult({required this.content, required this.nextUrls});
}

class _TocPageResult {
  final List<_ChapterDraft> chapters;

  final List<String> nextUrls;
  _TocPageResult({required this.chapters, required this.nextUrls});
}
