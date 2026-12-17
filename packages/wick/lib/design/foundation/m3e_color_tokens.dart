import 'dart:ui';

/// 设计系统颜色 token，用于无法直接映射到 ColorScheme 的语义场景
/// （封面蒙层文字、阅读画布、取色器等）。
class M3EColorTokens {
  static const Color coverForeground = Color(0xFFFFFFFF);
  static const Color coverScrim = Color(0xFF000000);
  static const Color transparent = Color(0x00000000);
  static const Color readerBlack = Color(0xFF000000);
  static const Color readerWhite = Color(0xFFFFFFFF);

  /// 为背景蒙层/状态层叠加透明度（仅供设计规范允许的 scrim/overlay 场景）。
  static Color applyOpacity(Color color, double opacity) =>
      color.withValues(alpha: opacity);

  /// 由 RGB 通道构造不透明颜色（供取色器等动态颜色场景）。
  static Color fromRgb(int red, int green, int blue) =>
      Color.fromARGB(255, red, green, blue);
}
