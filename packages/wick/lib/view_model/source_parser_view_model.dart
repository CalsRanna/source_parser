import 'dart:ui';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:signals/signals.dart';
import 'package:wick/design/design.dart';
import 'package:wick/util/color_extension.dart';
import 'package:wick/util/shared_preference_util.dart';
import 'package:wick/util/string_extension.dart';

class SourceParserViewModel {
  var isDarkMode = signal(false);
  var isEInkMode = signal(false);
  var themeMode = signal(ThemeMode.system);
  var useDynamicColor = signal(true);
  var schemeVariant = signal(DynamicSchemeVariant.expressive);
  var motionScheme = signal(M3EMotionScheme.expressive);
  var colorSeed = signal('#FF63BBD0');
  var coverDynamicColor = signal(true);
  var readerToolbarVibrant = signal(false);
  var dynamicLight = signal<ColorScheme?>(null);
  var dynamicDark = signal<ColorScheme?>(null);
  var screenSize = signal(Size.zero);
  var systemBrightness = signal(Brightness.light);

  AppThemeConfig get config => AppThemeConfig(
    themeMode: themeMode.value,
    eInkMode: isEInkMode.value,
    useDynamicColor: useDynamicColor.value,
    coverDynamicColor: coverDynamicColor.value,
    readerToolbarVibrant: readerToolbarVibrant.value,
    seedColor: _parseSeed(colorSeed.value),
    schemeVariant: schemeVariant.value,
    motionScheme: motionScheme.value,
  );

  bool get eInkEnabled => isEInkMode.value;

  bool get _effectiveDark {
    switch (themeMode.value) {
      case ThemeMode.dark:
        return true;
      case ThemeMode.light:
        return false;
      case ThemeMode.system:
        return systemBrightness.value == Brightness.dark;
    }
  }

  Future<void> initSignals() async {
    final mode = await SharedPreferenceUtil.getAppThemeMode();
    themeMode.value = _themeModeFromString(mode);
    isDarkMode.value = await SharedPreferenceUtil.getDarkMode();
    if (mode != 'system') {
      isDarkMode.value = mode == 'dark';
    }
    isEInkMode.value = await SharedPreferenceUtil.getEInkMode();
    colorSeed.value = await SharedPreferenceUtil.getColorSeed();
    useDynamicColor.value = await SharedPreferenceUtil.getUseDynamicColor();
    coverDynamicColor.value = await SharedPreferenceUtil.getCoverDynamicColor();
    readerToolbarVibrant.value =
        await SharedPreferenceUtil.getReaderToolbarVibrant();
    schemeVariant.value = _variantFromString(
      await SharedPreferenceUtil.getSchemeVariant(),
    );
    motionScheme.value = _motionFromString(
      await SharedPreferenceUtil.getMotionScheme(),
    );
    systemBrightness.value = PlatformDispatcher.instance.platformBrightness;
    isDarkMode.value = _effectiveDark;
    await loadDynamicColors();
  }

  Future<void> loadDynamicColors() async {
    try {
      final palette = await DynamicColorPlugin.getCorePalette();
      if (palette != null) {
        dynamicLight.value = ColorScheme.fromSeed(
          seedColor: Color(palette.primary.get(40)),
          brightness: Brightness.light,
          dynamicSchemeVariant: DynamicSchemeVariant.expressive,
        );
        dynamicDark.value = ColorScheme.fromSeed(
          seedColor: Color(palette.primary.get(80)),
          brightness: Brightness.dark,
          dynamicSchemeVariant: DynamicSchemeVariant.expressive,
        );
        return;
      }
      final accent = await DynamicColorPlugin.getAccentColor();
      if (accent != null) {
        dynamicLight.value = ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.light,
          dynamicSchemeVariant: DynamicSchemeVariant.expressive,
        );
        dynamicDark.value = ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.dark,
          dynamicSchemeVariant: DynamicSchemeVariant.expressive,
        );
      }
    } catch (_) {
      // 平台不支持动态取色时使用种子色。
    }
  }

  void setColorSeed(Color color) {
    final hex = color.toHex() ?? '#FF63BBD0';
    colorSeed.value = hex;
    SharedPreferenceUtil.setColorSeed(hex);
  }

  void setCoverDynamicColor(bool enabled) {
    coverDynamicColor.value = enabled;
    SharedPreferenceUtil.setCoverDynamicColor(enabled);
  }

  void setEInkMode(bool enabled) {
    isEInkMode.value = enabled;
    SharedPreferenceUtil.setEInkMode(enabled);
  }

  void setMotionScheme(M3EMotionScheme scheme) {
    motionScheme.value = scheme;
    SharedPreferenceUtil.setMotionScheme(_motionToString(scheme));
  }

  void setReaderToolbarVibrant(bool vibrant) {
    readerToolbarVibrant.value = vibrant;
    SharedPreferenceUtil.setReaderToolbarVibrant(vibrant);
  }

  void setSchemeVariant(DynamicSchemeVariant variant) {
    schemeVariant.value = variant;
    SharedPreferenceUtil.setSchemeVariant(_variantToString(variant));
  }

  void setThemeMode(ThemeMode mode) {
    themeMode.value = mode;
    isDarkMode.value = _effectiveDark;
    SharedPreferenceUtil.setAppThemeMode(_themeModeToString(mode));
    SharedPreferenceUtil.setDarkMode(isDarkMode.value);
  }

  void setUseDynamicColor(bool enabled) {
    useDynamicColor.value = enabled;
    SharedPreferenceUtil.setUseDynamicColor(enabled);
  }

  void syncSystemBrightness(Brightness brightness) {
    if (systemBrightness.value == brightness) return;
    systemBrightness.value = brightness;
    if (themeMode.value == ThemeMode.system) {
      isDarkMode.value = brightness == Brightness.dark;
    }
  }

  void toggleDarkMode() {
    final nextDark = !_effectiveDark;
    setThemeMode(nextDark ? ThemeMode.dark : ThemeMode.light);
  }

  void updateScreenSize(Size size) {
    screenSize.value = size;
  }

  static M3EMotionScheme _motionFromString(String value) {
    return value == 'standard'
        ? M3EMotionScheme.standard
        : M3EMotionScheme.expressive;
  }

  static String _motionToString(M3EMotionScheme scheme) {
    return scheme == M3EMotionScheme.standard ? 'standard' : 'expressive';
  }

  static Color _parseSeed(String seed) {
    return seed.toColor() ?? const Color(0xFF63BBD0);
  }

  static ThemeMode _themeModeFromString(String value) {
    return switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  static String _themeModeToString(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
  }

  static DynamicSchemeVariant _variantFromString(String value) {
    return switch (value) {
      'vibrant' => DynamicSchemeVariant.vibrant,
      'tonalSpot' => DynamicSchemeVariant.tonalSpot,
      'neutral' => DynamicSchemeVariant.neutral,
      _ => DynamicSchemeVariant.expressive,
    };
  }

  static String _variantToString(DynamicSchemeVariant variant) {
    return switch (variant) {
      DynamicSchemeVariant.vibrant => 'vibrant',
      DynamicSchemeVariant.tonalSpot => 'tonalSpot',
      DynamicSchemeVariant.neutral => 'neutral',
      _ => 'expressive',
    };
  }
}
