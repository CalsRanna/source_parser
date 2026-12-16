/// Legado 规则中 JavaScript 的执行接口。
///
/// P1 阶段提供 [LegadoExpressionJsRuntime]（纯 Dart 表达式求值器），后续阶段
/// 可注入 QuickJS 等完整 JS 运行时实现该接口。
abstract class LegadoJsRuntime {
  /// 执行脚本并返回结果。
  ///
  /// [bindings] 为 Legado `evalJS` 暴露的变量集合（如 `result`、`baseUrl`、
  /// `src`、`title`、`page` 等）。
  Object? evaluate(String script, Map<String, Object?> bindings);
}

/// 当前 JS 运行时无法处理该脚本（例如包含语句、函数定义等）。
class LegadoJsUnsupportedException implements Exception {
  final String message;

  const LegadoJsUnsupportedException(this.message);

  @override
  String toString() => 'LegadoJsUnsupportedException: $message';
}

/// 脚本执行出错（如引用了未定义变量、调用未知方法）。
class LegadoJsException implements Exception {
  final String message;

  const LegadoJsException(this.message);

  @override
  String toString() => 'LegadoJsException: $message';
}
