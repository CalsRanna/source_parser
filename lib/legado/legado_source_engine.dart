import 'dart:convert';

import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/legado/rule/analyze_rule.dart';
import 'package:source_parser/legado/rule/js_runtime.dart';
import 'package:source_parser/model/chapter_entity.dart';
import 'package:source_parser/model/debug.dart';
import 'package:source_parser/model/explore.dart';
import 'package:source_parser/model/source_entity.dart';
import 'package:source_parser/schema/book.dart';
import 'package:source_parser/schema/source.dart';

/// 阅读3（Legado）书源执行引擎。
///
/// P0 阶段仅提供分发骨架与书源解析，具体的搜索、详情、目录、正文、发现
/// 执行逻辑将在后续阶段（规则引擎、请求层、JS 运行时、流程编排）中实现。
class LegadoSourceEngine {
  LegadoSourceEngine._();

  static final LegadoSourceEngine instance = LegadoSourceEngine._();

  /// 从 `rawSource` 解析出 Legado 书源定义。
  LegadoBookSource parse(Source source) {
    if (source.rawSource.isEmpty) {
      throw StateError('Legado 书源缺少原始书源数据：${source.name}');
    }
    final json = jsonDecode(source.rawSource);
    if (json is! Map) {
      throw const FormatException('Legado 书源原始数据不是 JSON 对象');
    }
    return LegadoBookSource.fromJson(Map<String, dynamic>.from(json));
  }

  /// 创建规则解析器，供后续阶段的流程编排（搜索/详情/目录/正文）使用。
  AnalyzeRule createAnalyzeRule({
    required Object? content,
    String baseUrl = '',
    LegadoVariableStore? variables,
    LegadoJsRuntime? jsRuntime,
    Map<String, Object?> jsBindings = const {},
    Map<String, String> context = const {},
  }) {
    return AnalyzeRule(
      content: content,
      baseUrl: baseUrl,
      variables: variables,
      jsRuntime: jsRuntime,
      jsBindings: jsBindings,
      context: context,
    );
  }

  LegadoBookSource parseEntity(SourceEntity source) {
    if (source.rawSource.isEmpty) {
      throw StateError('Legado 书源缺少原始书源数据：${source.name}');
    }
    final json = jsonDecode(source.rawSource);
    if (json is! Map) {
      throw const FormatException('Legado 书源原始数据不是 JSON 对象');
    }
    return LegadoBookSource.fromJson(Map<String, dynamic>.from(json));
  }

  Future<List<Book>> search(Source source, String credential, {int page = 1}) {
    throw UnimplementedError('Legado 引擎搜索尚未实现：${source.name}');
  }

  Future<List<ExploreResult>> getExplore(Source source, {int page = 1}) {
    throw UnimplementedError('Legado 引擎发现尚未实现：${source.name}');
  }

  Future<Book> getInformation(Source source, String url) {
    throw UnimplementedError('Legado 引擎详情尚未实现：${source.name}');
  }

  Stream<ChapterEntity> getChapters(Source source, String url) {
    throw UnimplementedError('Legado 引擎目录尚未实现：${source.name}');
  }

  Future<String> getContent(
    Source source, {
    required String url,
    required String title,
    bool reacquire = false,
  }) {
    throw UnimplementedError('Legado 引擎正文尚未实现：${source.name}');
  }

  Stream<DebugResultEntity> debug(SourceEntity source) {
    throw UnimplementedError('Legado 引擎调试尚未实现：${source.name}');
  }
}
