import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import 'app_theme_config.dart';
import 'm3e_color_tokens.dart';
import 'm3e_motion.dart';
import 'm3e_shapes.dart';
import 'm3e_typography.dart';

/// ThemeData 总工厂（DESIGN.md §2~§8）。
class AppThemeFactory {
  static const List<TargetPlatform> _allPlatforms = [
    TargetPlatform.android,
    TargetPlatform.iOS,
    TargetPlatform.macOS,
    TargetPlatform.windows,
    TargetPlatform.linux,
    TargetPlatform.fuchsia,
  ];

  static ThemeData buildDark(
    AppThemeConfig config, {
    ColorScheme? dynamicScheme,
  }) {
    return _build(config, Brightness.dark, dynamicScheme);
  }

  static ThemeData buildLight(
    AppThemeConfig config, {
    ColorScheme? dynamicScheme,
  }) {
    return _build(config, Brightness.light, dynamicScheme);
  }

  static ThemeData _build(
    AppThemeConfig config,
    Brightness brightness,
    ColorScheme? dynamicScheme,
  ) {
    final eInk = config.eInkMode;
    final colors = _resolveScheme(config, brightness, dynamicScheme);
    final motion = M3EMotionTheme(
      scheme: config.motionScheme,
      enabled: !eInk,
      eInk: eInk,
    );

    // 统一点击反馈基调（DESIGN.md §6.2）：水波纹使用 InkRipple（InkSparkle 仅
    // 适用于 Android 12 强调场景，全平台使用会闪烁且脏），按压/悬停/聚焦
    // 状态层使用低透明度 onSurface / primary，E-Ink 下全部关闭。
    final splashColor = eInk
        ? Colors.transparent
        : M3EColorTokens.applyOpacity(colors.primary, 0.10);
    final hoverColor = eInk
        ? Colors.transparent
        : M3EColorTokens.applyOpacity(colors.onSurface, 0.08);
    final focusColor = eInk
        ? Colors.transparent
        : M3EColorTokens.applyOpacity(colors.onSurface, 0.10);

    final base = ThemeData(
      useMaterial3: true,
      brightness: eInk ? Brightness.light : brightness,
      colorScheme: colors,
      visualDensity: VisualDensity.standard,
      splashFactory: eInk ? NoSplash.splashFactory : InkRipple.splashFactory,
      splashColor: splashColor,
      highlightColor: Colors.transparent,
      hoverColor: hoverColor,
      focusColor: focusColor,
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) =>
            const Icon(HugeIcons.strokeRoundedArrowLeft01, size: 24),
        closeButtonIconBuilder: (_) =>
            const Icon(HugeIcons.strokeRoundedCancel01, size: 24),
      ),
      pageTransitionsTheme: eInk
          ? PageTransitionsTheme(
              builders: {
                for (final platform in _allPlatforms)
                  platform: const _NoAnimationPageTransitionsBuilder(),
              },
            )
          : PageTransitionsTheme(
              builders: {
                for (final platform in _allPlatforms)
                  platform: _expressiveTransition(platform),
              },
            ),
    );

    final text = base.textTheme;
    final typography = M3ETypography.fromTextTheme(text);
    // AppBar 标题组件 token（DESIGN.md §3.2 / §7.2）：M3 small top app bar
    // 基线是 titleLarge（22sp），中文方块字字面率高，22sp 视觉上偏大；收紧到
    // 20sp 并保留 Emphasized w600，使页面标题低于内容 Hero 大标题（headlineSmall
    // 24sp 以上）、高于页内分区标题（titleMediumEmphasized 16sp）。
    final appBarTitle = typography.titleLargeEmphasized.copyWith(
      fontSize: 20,
      height: 1.4,
      color: colors.onSurface,
    );
    final headlineSmallEmph = typography.headlineSmallEmphasized.copyWith(
      color: colors.onSurface,
    );
    final titleMediumEmph = typography.titleMediumEmphasized.copyWith(
      color: colors.onSurface,
    );
    final labelLargeEmph = typography.labelLargeEmphasized;
    final labelMedium = text.labelMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final labelMediumEmph = typography.labelMediumEmphasized;

    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: eInk
          ? BorderSide(color: colors.outline, width: 1)
          : BorderSide.none,
    );
    final sheetShape = RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      side: eInk
          ? BorderSide(color: colors.outline, width: 1)
          : BorderSide.none,
    );
    final dialogShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(28),
      side: eInk
          ? BorderSide(color: colors.outline, width: 1)
          : BorderSide.none,
    );

    final buttonShape = const StadiumBorder();
    final buttonStyle = ButtonStyle(
      shape: WidgetStatePropertyAll(buttonShape),
      minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
      textStyle: WidgetStatePropertyAll(labelLargeEmph),
      iconSize: const WidgetStatePropertyAll(20),
      elevation: const WidgetStatePropertyAll(0),
    );

    return base.copyWith(
      scaffoldBackgroundColor: colors.surface,
      canvasColor: colors.surface,
      appBarTheme: AppBarThemeData(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleSpacing: 8,
        titleTextStyle: appBarTitle,
        iconTheme: IconThemeData(color: colors.onSurface, size: 24),
        actionsIconTheme: IconThemeData(
          color: colors.onSurfaceVariant,
          size: 24,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        backgroundColor: colors.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colors.secondaryContainer,
        indicatorShape: const StadiumBorder(),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return labelMediumEmph.copyWith(color: colors.onSecondaryContainer);
          }
          return labelMedium;
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(size: 24, color: colors.onSecondaryContainer);
          }
          return IconThemeData(size: 24, color: colors.onSurfaceVariant);
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: colors.surfaceContainerLowest,
        indicatorColor: colors.secondaryContainer,
        indicatorShape: const StadiumBorder(),
        elevation: 0,
        selectedIconTheme: IconThemeData(
          size: 24,
          color: colors.onSecondaryContainer,
        ),
        unselectedIconTheme: IconThemeData(
          size: 24,
          color: colors.onSurfaceVariant,
        ),
        selectedLabelTextStyle: labelMediumEmph.copyWith(
          color: colors.onSecondaryContainer,
        ),
        unselectedLabelTextStyle: labelMedium,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: eInk ? colors.surface : colors.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: cardShape,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        elevation: 0,
        modalElevation: 0,
        showDragHandle: true,
        backgroundColor: colors.surfaceContainerLow,
        modalBackgroundColor: colors.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: M3EColorTokens.applyOpacity(
          colors.onSurfaceVariant,
          0.4,
        ),
        shape: sheetShape,
        clipBehavior: Clip.antiAlias,
      ),
      dialogTheme: DialogThemeData(
        elevation: 0,
        backgroundColor: colors.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: dialogShape,
        titleTextStyle: headlineSmallEmph,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: colors.inverseSurface,
        contentTextStyle: typography.bodyMediumEmphasized.copyWith(
          color: colors.onInverseSurface,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colors.surfaceContainerHighest,
        hintStyle: text.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
        labelStyle: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        floatingLabelStyle: text.bodyMedium?.copyWith(color: colors.primary),
        errorStyle: text.bodySmall?.copyWith(color: colors.error),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.error, width: 2),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        year2023: false,
        color: colors.primary,
        linearTrackColor: colors.surfaceContainerHighest,
        circularTrackColor: colors.surfaceContainerHighest,
      ),
      sliderTheme: SliderThemeData(
        year2023: false,
        activeTrackColor: colors.primary,
        inactiveTrackColor: colors.surfaceContainerHighest,
        thumbColor: colors.primary,
        overlayColor: M3EColorTokens.applyOpacity(colors.primary, 0.10),
        trackHeight: 6,
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(colors.surfaceContainer),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(0),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          ),
        ),
      ),
      searchBarTheme: SearchBarThemeData(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStatePropertyAll(colors.surfaceContainerHigh),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shadowColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 16),
        ),
        textStyle: WidgetStatePropertyAll(
          text.bodyLarge?.copyWith(color: colors.onSurface),
        ),
        hintStyle: WidgetStatePropertyAll(
          text.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(style: buttonStyle),
      elevatedButtonTheme: ElevatedButtonThemeData(style: buttonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: buttonStyle.copyWith(
          side: WidgetStatePropertyAll(BorderSide(color: colors.outline)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: buttonStyle),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        backgroundColor: colors.primaryContainer,
        foregroundColor: colors.onPrimaryContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: const StadiumBorder(),
        side: BorderSide(color: colors.outlineVariant),
        backgroundColor: colors.surface,
        selectedColor: colors.secondaryContainer,
        labelStyle: labelLargeEmph.copyWith(color: colors.onSurfaceVariant),
        secondaryLabelStyle: labelLargeEmph.copyWith(
          color: colors.onSecondaryContainer,
        ),
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.primary;
          return colors.surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.primary;
          return colors.outline;
        }),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.onPrimary;
          return colors.outline;
        }),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titleTextStyle: titleMediumEmph,
        subtitleTextStyle: text.bodySmall?.copyWith(
          color: colors.onSurfaceVariant,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: colors.inverseSurface,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: text.bodySmall?.copyWith(color: colors.onInverseSurface),
      ),
      dividerTheme: DividerThemeData(
        color: colors.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      extensions: [
        MotionExtensionsHolder.asExtension(motion),
        const M3EShapes(),
        typography,
        M3EAppearance(
          coverDynamicColor: config.coverDynamicColor && !eInk,
          readerToolbarVibrant: config.readerToolbarVibrant && !eInk,
        ),
      ],
    );
  }

  static ColorScheme _resolveScheme(
    AppThemeConfig config,
    Brightness brightness,
    ColorScheme? dynamicScheme,
  ) {
    if (config.eInkMode) {
      return ColorScheme.fromSeed(
        seedColor: const Color(0xFF000000),
        brightness: Brightness.light,
        dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
        contrastLevel: 1.0,
      );
    }
    if (config.useDynamicColor && dynamicScheme != null) {
      return dynamicScheme;
    }
    return ColorScheme.fromSeed(
      seedColor: config.seedColor,
      brightness: brightness,
      dynamicSchemeVariant: config.schemeVariant,
      contrastLevel: 0.0,
    );
  }
}

class MotionExtensionsHolder {
  static ThemeExtension asExtension(M3EMotionTheme motion) => motion;
}

PageTransitionsBuilder _expressiveTransition(TargetPlatform platform) {
  return switch (platform) {
    TargetPlatform.iOS ||
    TargetPlatform.macOS => const CupertinoPageTransitionsBuilder(),
    _ => const FadeForwardsPageTransitionsBuilder(),
  };
}

class _NoAnimationPageTransitionsBuilder extends PageTransitionsBuilder {
  const _NoAnimationPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}
