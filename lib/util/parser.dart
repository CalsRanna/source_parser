import 'dart:async';
import 'dart:convert';

import 'package:path_provider/path_provider.dart';
import 'package:source_parser/database/service.dart';
import 'package:source_parser/legado/legado_source_engine.dart';
import 'package:source_parser/legado/source_codec.dart';
import 'package:source_parser/model/chapter_entity.dart';
import 'package:source_parser/model/debug.dart';
import 'package:source_parser/model/explore.dart';
import 'package:source_parser/model/source_entity.dart';
import 'package:source_parser/schema/book.dart';
import 'package:source_parser/schema/source.dart';
import 'package:source_parser/util/cache_network.dart';
import 'package:source_parser/util/semaphore.dart';

/// 面向应用层的 Legado 书源解析入口（仅支持 Legado 文本书源）。
class Parser {
  static const debugCredential = '都市';

  /// 书源调试：依次执行搜索、详情、目录、正文。
  static Stream<DebugResultEntity> debug(
    SourceEntity source, {
    String? credential,
  }) async* {
    yield* LegadoSourceEngine.instance.debug(
      source,
      credential: credential,
    );
  }

  static Future<Stream<ChapterEntity>> getChapters(
    String name,
    String url,
    Source source,
    Duration duration,
    Duration timeout, {
    String? bookUrl,
  }) async {
    return LegadoSourceEngine.instance.getChapters(
      source,
      url,
      bookUrl: bookUrl,
    );
  }

  static Future<String> getContent({
    required String name,
    required String url,
    required Source source,
    required String title,
    required Duration timeout,
    bool reacquire = false,
    String? bookUrl,
  }) async {
    return LegadoSourceEngine.instance.getContent(
      source,
      url: url,
      title: title,
      bookUrl: bookUrl,
      reacquire: reacquire,
    );
  }

  static Future<List<ExploreResult>> getExplore(
    Source source,
    Duration duration,
    Duration timeout,
    int maxConcurrent, {
    int page = 1,
    bool onlyPaging = false,
  }) async {
    return LegadoSourceEngine.instance.getExplore(
      source,
      page: page,
      onlyPaging: onlyPaging,
    );
  }

  /// 加载发现页指定分类的某一页书籍（用于“更多”列表翻页）。
  static Future<List<Book>> getExploreCategory(
    Source source,
    String key,
    Duration duration,
    Duration timeout, {
    int page = 1,
  }) async {
    return LegadoSourceEngine.instance.getExploreCategory(
      source,
      key,
      page: page,
    );
  }

  static Future<Book> getInformation(
    String name,
    String url,
    Source source,
    Duration duration,
    Duration timeout,
  ) async {
    return LegadoSourceEngine.instance.getInformation(source, url);
  }

  static Future<String> getLatestChapter(
    String name,
    String url,
    Source source,
    Duration duration,
    Duration timeout,
  ) async {
    try {
      final book = await getInformation(name, url, source, duration, timeout);
      if (book.latestChapter.isNotEmpty) {
        return book.latestChapter;
      }
      final stream = await getChapters(
        name,
        book.catalogueUrl,
        source,
        duration,
        timeout,
        bookUrl: book.url.isEmpty ? null : book.url,
      );
      final chapter = await stream.last;
      return chapter.name;
    } catch (error) {
      return '解析失败';
    }
  }

  static Future<List<SourceEntity>> importLocalSource(String value) async {
    return SourceCodec.decode(value);
  }

  static Future<List<SourceEntity>> importNetworkSource(
      String url, Duration timeout) async {
    final directory = await getApplicationCacheDirectory();
    final network = CachedNetwork(
      cacheDirectory: directory,
      timeout: timeout,
    );
    final html = await network.request(url, reacquire: true);
    return SourceCodec.decode(html);
  }

  /// 校验全部书源：逐个执行调试流程，正文阶段成功则视为有效。
  static Future<Stream<int>> validate(
    String credential,
    int maxConcurrent,
    Duration duration,
    Duration timeout,
  ) async {
    final sourceEntities =
        await DatabaseService.instance.laconic.table('book_sources').get();
    final sources =
        sourceEntities.map((e) => Source.fromJson(e.toMap())).toList();

    var closed = 0;
    final controller = StreamController<int>();
    final semaphore = Semaphore(maxConcurrent);
    for (var source in sources) {
      await semaphore.acquire();
      _validateLegado(source, credential).then((valid) {
        if (valid) controller.add(source.id);
        semaphore.release();
        closed++;
        if (closed == sources.length) controller.close();
      });
    }
    return controller.stream;
  }

  static Future<bool> _validateLegado(Source source, String credential) async {
    try {
      final entity = SourceEntity.fromJson(source.toJson());
      final legadoSource = LegadoSourceEngine.instance.parse(source);
      final keyword = legadoSource.getCheckKeyword(credential);
      var valid = false;
      await for (final result in LegadoSourceEngine.instance.debug(
        entity,
        credential: keyword,
      )) {
        if (result.title != '正文') continue;
        try {
          final decoded = jsonDecode(result.json);
          if (decoded is Map && decoded.containsKey('error')) continue;
        } catch (_) {
          // 非法 JSON 按失败处理。
          continue;
        }
        valid = true;
      }
      return valid;
    } catch (_) {
      return false;
    }
  }
}
