import 'package:flutter/services.dart';

/// M3E 触觉反馈分级（DESIGN.md §6.3），集中管理避免页面直接调用 HapticFeedback。
class M3EHaptics {
  const M3EHaptics._();

  /// 轻度确认：导航切换、按钮组切换、开关、Chip 选择。
  static Future<void> selection() => HapticFeedback.selectionClick();

  /// 中度触发：展开 FAB Menu、加入/移出书架、收藏。
  static Future<void> light() => HapticFeedback.lightImpact();

  /// 重度强调：长按呼出操作 Sheet、确认危险删除。
  static Future<void> heavy() => HapticFeedback.heavyImpact();
}
