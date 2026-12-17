import 'dart:convert';

/// 支持中断-重放异步网络请求的 JS 运行时。
abstract class LegadoAsyncJsRuntime implements LegadoJsRuntime {
  Future<Object?> evaluateAsync(String script, Map<String, Object?> bindings);

  /// 重放同步操作：遇到 [LegadoJsSuspendException] 时解析请求后重试。
  Future<T> runWithReplay<T>(T Function() action);
}

/// 脚本执行出错（如引用了未定义变量、调用未知方法）。
class LegadoJsException implements Exception {
  final String message;

  const LegadoJsException(this.message);

  @override
  String toString() => 'LegadoJsException: $message';
}

/// JS 脚本执行超过时限被中断（如死循环或超长计算）。
class LegadoJsTimeoutException extends LegadoJsException {
  final Duration timeout;

  LegadoJsTimeoutException(this.timeout)
      : super('JS 脚本执行超时（${timeout.inMilliseconds}ms）');

  @override
  String toString() => 'LegadoJsTimeoutException: $message';
}

/// 支持加载并缓存书源 `jsLib` 公共脚本的 JS 运行时。
abstract class LegadoJsLibraryBindable {
  /// 首次执行 [script] 并把其中定义的函数/变量保留在全局作用域。
  void ensureJsLibrary(String script, Map<String, Object?> bindings);
}

/// 需要通过 Dart 侧异步网络请求完成的调用（如 `java.ajax`）。
///
/// JS 运行时同步执行脚本时，如果遇到尚未缓存的网络请求，会抛出
/// [LegadoJsSuspendException]；外层重放器完成请求并把响应写入记忆表后
/// 重新执行整个脚本（或整个规则操作）。
class LegadoJsPendingRequest {
  /// 记忆表键，由 [kind] 与 [params] 稳定生成。
  final String id;

  /// 请求类型：`ajax`、`connect`、`get`、`head`、`post`。
  final String kind;

  /// 请求参数（url、header、body、timeout 等）。
  final Map<String, Object?> params;

  const LegadoJsPendingRequest({
    required this.id,
    required this.kind,
    required this.params,
  });

  Map<String, Object?> toJson() {
    return {'id': id, 'kind': kind, 'params': params};
  }

  static String buildId(String kind, Map<String, Object?> params) {
    return '$kind:${jsonEncode(params)}';
  }

  static LegadoJsPendingRequest? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final kind = json['kind'];
    if (id is! String || kind is! String) return null;
    final rawParams = json['params'];
    final params = <String, Object?>{};
    if (rawParams is Map) {
      rawParams.forEach((key, value) {
        params[key.toString()] = value;
      });
    }
    return LegadoJsPendingRequest(id: id, kind: kind, params: params);
  }
}

/// 允许同步解析代码（如 `@webJs` 规则）读写重放记忆表并主动挂起。
abstract class LegadoJsReplayMemo {
  /// 读取重放记忆表中的响应数据，不存在时返回 null。
  Map<String, Object?>? readReplayMemo(String id);

  /// 抛出携带 [request] 的 [LegadoJsSuspendException]，等待外层解析后重放。
  Never suspendForReplay(LegadoJsPendingRequest request);
}

/// 可绑定当前规则分析器的 JS 运行时。
abstract class LegadoJsRuleBindable {
  void popRule();

  void pushRule(LegadoJsRuleBridge bridge);
}

/// 规则分析器向 JS 暴露的 `java` 对象能力（`java.getString` 等）。
abstract class LegadoJsRuleBridge {
  String get baseUrl;

  Object? get content;

  String get(String key);

  List<Object> getElements(String? ruleStr, {Object? content});

  String getString(String? ruleStr, {Object? content, bool isUrl = false});

  List<String>? getStringList(
    String? ruleStr, {
    Object? content,
    bool isUrl = false,
  });

  String put(String key, String value);

  Object? setContent(Object? content, {String? baseUrl});
}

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

/// 脚本因等待异步网络请求而中断。
class LegadoJsSuspendException implements Exception {
  final List<LegadoJsPendingRequest> requests;

  const LegadoJsSuspendException(this.requests);

  @override
  String toString() =>
      'LegadoJsSuspendException: ${requests.map((e) => e.id).join(', ')}';
}

/// 当前 JS 运行时无法处理该脚本（例如包含语句、函数定义等）。
class LegadoJsUnsupportedException implements Exception {
  final String message;

  const LegadoJsUnsupportedException(this.message);

  @override
  String toString() => 'LegadoJsUnsupportedException: $message';
}
