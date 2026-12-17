import 'package:signals/signals.dart';
import 'package:source_parser/model/debug.dart';
import 'package:source_parser/model/source_entity.dart';
import 'package:source_parser/util/parser.dart' show Parser;

class SourceFormDebugViewModel {
  final source = signal(SourceEntity());

  final _searchResult = signal(DebugResultEntity());
  final _informationResult = signal(DebugResultEntity());
  final _catalogueResult = signal(DebugResultEntity());
  final _contentResult = signal(DebugResultEntity());

  Stream<DebugResultEntity> debug() async* {
    await for (final item in Parser.debug(source.value)) {
      switch (item.title) {
        case '搜索':
          _searchResult.value = item;
          break;
        case '详情':
          _informationResult.value = item;
          break;
        case '目录':
          _catalogueResult.value = item;
          break;
        case '正文':
          _contentResult.value = item;
          break;
      }
      yield item;
    }
  }
}
