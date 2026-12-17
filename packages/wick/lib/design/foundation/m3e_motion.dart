import 'package:flutter/material.dart';
import 'package:motor/motor.dart';

/// 兼容旧代码的静态动效常量（新代码请使用 `context.m3eMotion`）。
class M3EMotion {
  static const Curve spatial = Curves.easeOutCubic;
  static const Curve effects = Curves.easeInOutCubicEmphasized;
  static const Curve linear = Curves.linear;
  static const Duration fast = Duration(milliseconds: 200);
  static const Duration standard = Duration(milliseconds: 300);
}

/// 动效物理方案（DESIGN.md §6.1）。
enum M3EMotionScheme { expressive, standard }

/// 挂在 ThemeData.extensions 上的 M3E 弹簧动效 Token。
///
/// 所有核心交互都应通过该扩展获取 [Motion] / [Curve] / [Duration]，
/// 从而在 E-Ink 模式下自动降级为零动画。
class M3EMotionTheme extends ThemeExtension<M3EMotionTheme> {
  static const zero = Duration.zero;

  final M3EMotionScheme scheme;

  /// false 时表示墨水屏或用户要求减少动画：所有动画时长归零。
  final bool enabled;

  final bool eInk;

  const M3EMotionTheme({
    this.scheme = M3EMotionScheme.expressive,
    this.enabled = true,
    this.eInk = false,
  });

  Duration get defaultDuration =>
      !enabled ? zero : Duration(milliseconds: _expressive ? 360 : 260);

  Motion get defaultEffects => enabled
      ? Motion.customSpring(
          SpringDescription.withDampingRatio(
            mass: 1,
            stiffness: 1600,
            ratio: 1,
          ),
          snapToEnd: true,
        )
      : const Motion.instant();

  Curve get defaultEffectsCurve => _curve(defaultEffects);

  Motion get defaultSpatial {
    if (!enabled) return const Motion.instant();
    return Motion.customSpring(
      SpringDescription.withDampingRatio(
        mass: 1,
        stiffness: _expressive ? 380 : 700,
        ratio: _expressive ? 0.80 : 0.90,
      ),
      snapToEnd: true,
    );
  }

  Curve get defaultSpatialCurve => _curve(defaultSpatial);

  // ---- 供 Animated* / Curve 使用的等价曲线与时长 ----

  Duration get fastDuration =>
      !enabled ? zero : Duration(milliseconds: _expressive ? 240 : 160);

  Motion get fastEffects => enabled
      ? Motion.customSpring(
          SpringDescription.withDampingRatio(
            mass: 1,
            stiffness: 3800,
            ratio: 1,
          ),
          snapToEnd: true,
        )
      : const Motion.instant();

  Curve get fastEffectsCurve => _curve(fastEffects);
  // ---- 弹簧物理参数 ----

  Motion get fastSpatial {
    if (!enabled) return const Motion.instant();
    return Motion.customSpring(
      SpringDescription.withDampingRatio(
        mass: 1,
        stiffness: _expressive ? 800 : 1400,
        ratio: _expressive ? 0.60 : 0.90,
      ),
      snapToEnd: true,
    );
  }

  Curve get fastSpatialCurve => _curve(fastSpatial);

  Duration get slowDuration =>
      !enabled ? zero : Duration(milliseconds: _expressive ? 460 : 320);
  Motion get slowEffects => enabled
      ? Motion.customSpring(
          SpringDescription.withDampingRatio(mass: 1, stiffness: 800, ratio: 1),
          snapToEnd: true,
        )
      : const Motion.instant();
  Curve get slowEffectsCurve => _curve(slowEffects);
  Motion get slowSpatial {
    if (!enabled) return const Motion.instant();
    return Motion.customSpring(
      SpringDescription.withDampingRatio(
        mass: 1,
        stiffness: _expressive ? 200 : 300,
        ratio: _expressive ? 0.80 : 0.90,
      ),
      snapToEnd: true,
    );
  }

  Curve get slowSpatialCurve => _curve(slowSpatial);
  bool get _expressive => scheme == M3EMotionScheme.expressive;

  @override
  M3EMotionTheme copyWith({
    M3EMotionScheme? scheme,
    bool? enabled,
    bool? eInk,
  }) {
    return M3EMotionTheme(
      scheme: scheme ?? this.scheme,
      enabled: enabled ?? this.enabled,
      eInk: eInk ?? this.eInk,
    );
  }

  @override
  M3EMotionTheme lerp(M3EMotionTheme? other, double t) {
    if (other == null) return this;
    return t < 0.5 ? this : other;
  }

  Curve _curve(Motion motion) {
    if (!enabled) return Curves.linear;
    return MotionCurve(motion: motion);
  }
}


/// 供业务层使用的弹簧 Token 选择器（避免页面直接导入 motor）。
enum M3ESpringToken {
  fastSpatial,
  defaultSpatial,
  slowSpatial,
  fastEffects,
  defaultEffects,
  slowEffects,
}

/// 弹簧数值门面：按 Token 驱动任意由 [t] 派生的视觉属性，
/// 自动响应 E-Ink 与系统“减弱动画”。
class M3ESpringValue extends StatelessWidget {
  final double value;
  final double? from;
  final M3ESpringToken token;
  final Widget Function(BuildContext context, double t) builder;

  const M3ESpringValue({
    super.key,
    required this.value,
    required this.token,
    required this.builder,
    this.from,
  });

  @override
  Widget build(BuildContext context) {
    final base =
        Theme.of(context).extension<M3EMotionTheme>() ??
        const M3EMotionTheme();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final motion = (reduceMotion && base.enabled)
        ? base.copyWith(enabled: false)
        : base;
    if (!motion.enabled) return builder(context, value);
    final spring = switch (token) {
      M3ESpringToken.fastSpatial => motion.fastSpatial,
      M3ESpringToken.defaultSpatial => motion.defaultSpatial,
      M3ESpringToken.slowSpatial => motion.slowSpatial,
      M3ESpringToken.fastEffects => motion.fastEffects,
      M3ESpringToken.defaultEffects => motion.defaultEffects,
      M3ESpringToken.slowEffects => motion.slowEffects,
    };
    return SingleMotionBuilder(
      motion: spring,
      value: value,
      from: from,
      builder: (context, t, _) => builder(context, t),
    );
  }
}

/// 屏幕上滑 + 淡入的弹簧进场包装器（用于浮层、面板、工具栏、卡片入场）。
///
/// 直接由 motor 弹簧物理驱动，可中断并自动响应 E-Ink 与系统“减弱动画”。
class M3ESpringEntrance extends StatelessWidget {
  final Widget child;
  final bool visible;
  final double offsetY;
  final bool fromTop;

  const M3ESpringEntrance({
    super.key,
    required this.child,
    this.visible = true,
    this.offsetY = 0.18,
    this.fromTop = false,
  });

  @override
  Widget build(BuildContext context) {
    final base =
        Theme.of(context).extension<M3EMotionTheme>() ??
        const M3EMotionTheme();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final motion = (reduceMotion && base.enabled)
        ? base.copyWith(enabled: false)
        : base;
    if (!motion.enabled) return child;
    return SingleMotionBuilder(
      motion: motion.defaultSpatial,
      value: visible ? 1.0 : 0.0,
      from: 0.0,
      builder: (context, t, child) {
        final dy = (1 - t) * offsetY * (fromTop ? -1 : 1) * 240;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(0, dy), child: child),
        );
      },
      child: child,
    );
  }
}
