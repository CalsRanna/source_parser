import 'package:wick/model/source_entity.dart';
import 'package:wick_engine/legado/interaction/legado_interaction_scope.dart';

/// 搜索期间被拦截的「需要登录或验证」书源。
class SearchBlockedSource {
  final SourceEntity source;
  final LegadoInteractionKind kind;

  /// 触发交互的页面地址（验证码图片或网页验证地址）。
  final String url;

  const SearchBlockedSource({
    required this.source,
    required this.kind,
    this.url = '',
  });

  String get key => source.url.isNotEmpty ? source.url : '${source.id}';

  String get name => source.name.isNotEmpty ? source.name : source.url;

  String get kindLabel => switch (kind) {
    LegadoInteractionKind.login => '需要登录',
    LegadoInteractionKind.captcha => '需要验证码',
    LegadoInteractionKind.browser => '需要网页验证',
  };
}
