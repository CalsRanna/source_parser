import 'dart:async';

import 'package:wick/database/source_service.dart';
import 'package:wick/model/available_source_entity.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/cover_entity.dart';
import 'package:wick/model/parser_search_result_entity.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/schema/source.dart' as schema;
import 'package:wick/util/semaphore.dart';
import 'package:wick/util/shared_preference_util.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';

/// 按书名在所有已启用的 Legado 书源中搜索，供“可用书源/封面选择”使用。
class ParserUtil {
  static ParserUtil instance = ParserUtil._internal();
  ParserUtil._internal();

  Stream<AvailableSourceEntity> getAvailableSources(BookEntity book) async* {
    var stream = search(book.name);
    var broadcastStream = stream.asBroadcastStream();
    await for (var item in broadcastStream) {
      if (item.book.name == book.name && item.book.author == book.author) {
        yield item.availableSource;
      }
    }
  }

  Stream<CoverEntity> getCovers(BookEntity book) async* {
    var stream = search(book.name);
    var broadcastStream = stream.asBroadcastStream();
    await for (var item in broadcastStream) {
      if (item.book.name == book.name && item.book.author == book.author) {
        yield item.cover;
      }
    }
  }

  Stream<ParserSearchResultEntity> search(String credential) async* {
    final maxConcurrent = await SharedPreferenceUtil.getMaxConcurrent();
    final bookSources = await SourceService().getEnabledBookSources();
    final semaphore = Semaphore(maxConcurrent);
    final controller = StreamController<ParserSearchResultEntity>();
    var closed = 0;
    for (final source in bookSources) {
      await semaphore.acquire();
      _searchSource(source, credential)
          .then((results) {
            for (final result in results) {
              controller.add(result);
            }
          })
          .whenComplete(() {
            semaphore.release();
            closed++;
            if (closed == bookSources.length) controller.close();
          });
    }
    if (bookSources.isEmpty) controller.close();
    yield* controller.stream;
  }

  Future<List<ParserSearchResultEntity>> _searchSource(
    SourceEntity bookSource,
    String credential,
  ) async {
    final results = <ParserSearchResultEntity>[];
    try {
      final books = await LegadoSourceEngine.instance.search(
        schema.Source.fromJson(bookSource.toJson()),
        credential,
        // 换源/封面后台搜索同样禁止书源弹窗打断。
        interactive: false,
      );
      for (final book in books) {
        final bookEntity = BookEntity()
          ..author = book.author
          ..category = book.category
          ..cover = book.cover
          ..introduction = book.introduction
          ..latestChapter = book.latestChapter
          ..name = book.name
          ..url = book.url
          ..sourceId = bookSource.id;
        results.add(
          ParserSearchResultEntity(
            availableSource: AvailableSourceEntity()
              ..name = bookSource.name
              ..url = book.url
              ..latestChapter = book.latestChapter
              ..sourceId = bookSource.id,
            book: bookEntity,
            chapters: const [],
            cover: CoverEntity()..url = book.cover,
          ),
        );
      }
    } catch (_) {
      // 单个书源失败时跳过。
    }
    return results;
  }
}
