import 'dart:async';

/// 解析后的 `concurrentRate` 限流配置：在 [window] 内最多允许 [permits] 次请求。
class LegadoRateLimit {
  final int permits;
  final Duration window;

  const LegadoRateLimit({
    required this.permits,
    required this.window,
  });

  @override
  String toString() => '$permits/${window.inMilliseconds}ms';
}

/// 解析 Legado 书源的 `concurrentRate` 字段。
///
/// 支持 `1/1000`、`3/1000`、`1,3000` 等 `次数/毫秒` 写法；仅填写数字时视为
/// `1/毫秒`（例如 `1000` 等价于 `1/1000`）。空值、`0` 或非法格式返回 `null`。
LegadoRateLimit? parseLegadoConcurrentRate(String? raw) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty) return null;
  final separator = RegExp(r'[/,]');
  List<String> parts;
  if (separator.hasMatch(text)) {
    parts = text.split(separator).map((item) => item.trim()).toList();
    if (parts.length != 2) return null;
  } else {
    parts = ['1', text];
  }
  final permits = num.tryParse(parts[0]);
  final windowMs = num.tryParse(parts[1]);
  if (permits == null || windowMs == null) return null;
  if (permits < 1 || windowMs <= 0) return null;
  return LegadoRateLimit(
    permits: permits.floor(),
    window: Duration(milliseconds: windowMs.round()),
  );
}

/// 按书源 key 串行执行的请求限流器。
///
/// 使用滑动窗口：同一 key 在 [LegadoRateLimit.window] 内最多放行
/// [LegadoRateLimit.permits] 次请求，超出的请求会等待窗口释放。
class LegadoRequestRateLimiter {
  final DateTime Function() _now;
  final Future<void> Function(Duration) _delay;
  final Map<String, _RateLimitState> _states = {};

  LegadoRequestRateLimiter({
    DateTime Function()? now,
    Future<void> Function(Duration)? delay,
  })  : _now = now ?? DateTime.now,
        _delay = delay ?? Future<void>.delayed;

  /// 清空全部书源的窗口状态。
  void reset() => _states.clear();

  /// 请求一个放行槽位；[rawRate] 为空或非法时立即返回。
  Future<void> acquire(String key, String? rawRate) {
    final rule = parseLegadoConcurrentRate(rawRate);
    if (rule == null) return Future<void>.value();
    final stateKey = key.isEmpty ? '__default__' : key;
    final state = _states.putIfAbsent(stateKey, _RateLimitState.new);
    final previous = state.tail;
    final completer = Completer<void>();
    state.tail = previous.then((_) async {
      try {
        await _waitForSlot(state, rule);
        if (!completer.isCompleted) completer.complete();
      } catch (error, stackTrace) {
        if (!completer.isCompleted) completer.completeError(error, stackTrace);
      }
    });
    // 防止前一个任务的异常传播到队列尾部导致后续请求永久失败。
    state.tail = state.tail.catchError((_) {});
    return completer.future;
  }

  Future<void> _waitForSlot(_RateLimitState state, LegadoRateLimit rule) async {
    while (true) {
      final current = _now();
      state.timestamps
          .removeWhere((time) => current.difference(time) >= rule.window);
      if (state.timestamps.length < rule.permits) {
        state.timestamps.add(current);
        return;
      }
      final oldest = state.timestamps.first;
      final elapsed = current.difference(oldest);
      final wait = rule.window - elapsed;
      if (wait > Duration.zero) {
        await _delay(wait);
      } else {
        await _delay(const Duration(milliseconds: 1));
      }
    }
  }
}

class _RateLimitState {
  final List<DateTime> timestamps = <DateTime>[];
  Future<void> tail = Future<void>.value();
}
