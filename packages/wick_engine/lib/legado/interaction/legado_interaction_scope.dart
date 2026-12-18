import 'dart:async';

/// 书源执行过程中可能需要用户参与交互的类型。
enum LegadoInteractionKind {
  /// 需要用户登录（打开登录页或刷新登录视图）。
  login,

  /// 需要用户输入验证码（`java.getVerificationCode`）。
  captcha,

  /// 需要用户在可见 WebView 中完成网页验证（`java.startBrowserAwait` 等）。
  browser,
}

/// 一次被拦截的交互请求。
class LegadoInteractionRequest {
  final LegadoInteractionKind kind;
  final String sourceKey;
  final String sourceName;
  final String url;

  const LegadoInteractionRequest({
    required this.kind,
    this.sourceKey = '',
    this.sourceName = '',
    this.url = '',
  });
}

typedef LegadoInteractionBlockedHandler =
    void Function(LegadoInteractionRequest request);

/// 书源执行时的交互策略（通过 Zone 传递，按调用隔离）。
///
/// 批量/后台场景（例如全书源搜索、书源校验）需要禁止书源拉起
/// WebView、登录页、验证码弹窗与 Toast，避免多个书源同时触发时
/// 持续打断用户；被拦截的请求通过 [onBlocked] 上报。
class LegadoInteractionScope {
  static final Object _zoneKey = Object();

  static const LegadoInteractionScope permissive = LegadoInteractionScope._(
    isInteractive: true,
  );

  final bool isInteractive;
  final LegadoInteractionBlockedHandler? onBlocked;

  const LegadoInteractionScope._({
    required this.isInteractive,
    this.onBlocked,
  });

  /// 当前执行上下文的交互策略；未显式指定时允许交互。
  static LegadoInteractionScope get current {
    final scope = Zone.current[_zoneKey];
    return scope is LegadoInteractionScope ? scope : permissive;
  }

  /// 在指定交互策略下执行 [body]。
  ///
  /// [interactive] 为 false 时会拦截所有交互式 UI 动作，并通过
  /// [onBlocked] 上报需要用户处理的书源。
  static T run<T>(
    T Function() body, {
    required bool interactive,
    LegadoInteractionBlockedHandler? onBlocked,
  }) {
    if (interactive) return body();
    return runZoned(
      body,
      zoneValues: {
        _zoneKey: LegadoInteractionScope._(
          isInteractive: false,
          onBlocked: onBlocked,
        ),
      },
    );
  }

  /// 上报一次被拦截的交互请求；未配置回调或回调抛错时静默忽略。
  void report({
    required LegadoInteractionKind kind,
    String sourceKey = '',
    String sourceName = '',
    String url = '',
  }) {
    final handler = onBlocked;
    if (handler == null) return;
    try {
      handler(
        LegadoInteractionRequest(
          kind: kind,
          sourceKey: sourceKey,
          sourceName: sourceName,
          url: url,
        ),
      );
    } catch (_) {
      // 上报失败不影响书源执行。
    }
  }
}
