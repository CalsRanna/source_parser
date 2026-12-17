import 'package:flutter/material.dart';

import 'm3e_color_tokens.dart';
import 'm3e_motion.dart';
import 'm3e_typography.dart';

/// BuildContext 便捷扩展：`context.colorScheme` / `context.m3eText` /
/// `context.m3eMotion` / `context.m3eShapes` / `context.m3eAppearance`。
extension M3EContextExt on BuildContext {
  ColorScheme get colorScheme => Theme.of(this).colorScheme;

  M3EAppearance get m3eAppearance =>
      Theme.of(this).extension<M3EAppearance>() ?? const M3EAppearance();

  /// 页面左右安全边距（Compact 16 / 其余 24）。
  double get m3eHorizontalPadding =>
      MediaQuery.sizeOf(this).width < 600 ? 16 : 24;

  /// 桌面级宽屏。
  bool get m3eIsDesktop =>
      Theme.of(this).platform == TargetPlatform.macOS ||
      Theme.of(this).platform == TargetPlatform.windows ||
      Theme.of(this).platform == TargetPlatform.linux;

  M3EMotionTheme get m3eMotion =>
      Theme.of(this).extension<M3EMotionTheme>() ?? const M3EMotionTheme();

  /// 墨水屏无动画/单色模式（页面请勿直接判断 isEInk，改用主题与动效 token）。
  bool get m3eStatic => !m3eMotion.enabled;

  M3ETypography get m3eText =>
      Theme.of(this).extension<M3ETypography>() ??
      M3ETypography.fromTextTheme(Theme.of(this).textTheme);

  TextTheme get textTheme => Theme.of(this).textTheme;
}
