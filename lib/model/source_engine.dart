/// 书源所使用的解析引擎类型。
enum SourceEngine {
  /// 应用自有的书源规则格式。
  native('native'),

  /// 阅读3（Legado）书源格式。
  legado('legado');

  final String value;
  const SourceEngine(this.value);

  static SourceEngine fromValue(Object? value) {
    for (final engine in SourceEngine.values) {
      if (engine.value == value) return engine;
    }
    return SourceEngine.native;
  }
}
