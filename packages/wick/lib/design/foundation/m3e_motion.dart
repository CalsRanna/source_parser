import 'package:flutter/animation.dart';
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

/// 屏幕上滑 + 淡入的弹簧进场包装器（用于浮层、面板、工具栏）。
class M3ESpringEntrance extends StatefulWidget {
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
  State<M3ESpringEntrance> createState() => _M3ESpringEntranceState();
}

class _M3ESpringEntranceState extends State<M3ESpringEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curve;
  bool _initialized = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      child: widget.child,
      builder: (context, child) {
        final t = _curve.value;
        final dy = (1 - t) * widget.offsetY * (widget.fromTop ? -1 : 1);
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(0, dy * 240), child: child),
        );
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final motion = Theme.of(context).extension<M3EMotionTheme>();
      final enabled = motion?.enabled ?? true;
      _controller.duration = motion?.defaultDuration ?? Duration.zero;
      final curved = motion?.defaultSpatialCurve;
      if (curved != null && enabled) {
        _curve = CurvedAnimation(parent: _controller, curve: curved);
      } else {
        _curve = CurvedAnimation(parent: _controller, curve: Curves.linear);
      }
      _controller.value = widget.visible ? 1 : 0;
    }
  }

  @override
  void didUpdateWidget(covariant M3ESpringEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    final motion = Theme.of(context).extension<M3EMotionTheme>();
    final duration = motion?.defaultDuration ?? Duration.zero;
    _controller.duration = duration;
    if (widget.visible && _controller.value < 1) {
      _controller.animateTo(1);
    } else if (!widget.visible && _controller.value > 0) {
      _controller.animateBack(
        0,
        duration: motion?.fastDuration ?? Duration.zero,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _curve = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    if (widget.visible) _controller.value = 1;
  }
}
