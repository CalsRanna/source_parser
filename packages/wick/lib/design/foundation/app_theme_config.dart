import 'package:flutter/material.dart';

import 'm3e_motion.dart';

/// 纯配置值对象：AppThemeFactory 唯一输入，不依赖任何业务层。
class AppThemeConfig {
  final ThemeMode themeMode;
  final bool eInkMode;
  final bool useDynamicColor;
  final bool coverDynamicColor;
  final bool readerToolbarVibrant;
  final Color seedColor;
  final DynamicSchemeVariant schemeVariant;
  final M3EMotionScheme motionScheme;

  const AppThemeConfig({
    this.themeMode = ThemeMode.system,
    this.eInkMode = false,
    this.useDynamicColor = true,
    this.coverDynamicColor = true,
    this.readerToolbarVibrant = false,
    this.seedColor = const Color(0xFF63BBD0),
    this.schemeVariant = DynamicSchemeVariant.expressive,
    this.motionScheme = M3EMotionScheme.expressive,
  });

  AppThemeConfig copyWith({
    ThemeMode? themeMode,
    bool? eInkMode,
    bool? useDynamicColor,
    bool? coverDynamicColor,
    bool? readerToolbarVibrant,
    Color? seedColor,
    DynamicSchemeVariant? schemeVariant,
    M3EMotionScheme? motionScheme,
  }) {
    return AppThemeConfig(
      themeMode: themeMode ?? this.themeMode,
      eInkMode: eInkMode ?? this.eInkMode,
      useDynamicColor: useDynamicColor ?? this.useDynamicColor,
      coverDynamicColor: coverDynamicColor ?? this.coverDynamicColor,
      readerToolbarVibrant: readerToolbarVibrant ?? this.readerToolbarVibrant,
      seedColor: seedColor ?? this.seedColor,
      schemeVariant: schemeVariant ?? this.schemeVariant,
      motionScheme: motionScheme ?? this.motionScheme,
    );
  }
}
