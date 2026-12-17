import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_new_shapes/material_new_shapes.dart';

import '../foundation/m3e_context_ext.dart';

/// 线性任务进度门面：底层为 M3E 波浪进度条，墨水屏自动降级。
class LinearLoadingIndicator extends StatelessWidget {
  final double? value;

  const LinearLoadingIndicator({super.key, this.value});

  @override
  Widget build(BuildContext context) {
    return M3EWavyProgressIndicator(value: value, height: 14);
  }
}

/// 兼容旧接口的加载指示器门面。
class LoadingIndicator extends StatelessWidget {
  final double? size;
  final double? strokeWidth;

  const LoadingIndicator({super.key, this.size, this.strokeWidth});

  @override
  Widget build(BuildContext context) {
    return M3ELoadingIndicator(size: size ?? 36);
  }
}

/// M3E 多边形形变加载指示器（DESIGN.md §7.7）。
///
/// 墨水屏模式下自动回退为静态描边文字。
class M3ELoadingIndicator extends StatefulWidget {
  final double size;
  final Color? color;
  final Color? baseColor;

  const M3ELoadingIndicator({
    super.key,
    this.size = 36,
    this.color,
    this.baseColor,
  });

  @override
  State<M3ELoadingIndicator> createState() => _M3ELoadingIndicatorState();
}

/// M3E 波浪线性进度条（DESIGN.md §7.7）。
class M3EWavyProgressIndicator extends StatefulWidget {
  /// 0.0~1.0；为 null 时是不确定进度。
  final double? value;
  final double height;
  final Color? color;

  const M3EWavyProgressIndicator({
    super.key,
    this.value,
    this.height = 14,
    this.color,
  });

  @override
  State<M3EWavyProgressIndicator> createState() =>
      _M3EWavyProgressIndicatorState();
}

class _LoadingPainter extends CustomPainter {
  final Morph morph;
  final double progress;
  final double rotation;
  final double scale;
  final Color primary;
  final Color base;

  _LoadingPainter({
    required this.morph,
    required this.progress,
    required this.rotation,
    required this.scale,
    required this.primary,
    required this.base,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;
    canvas.drawCircle(center, radius * 0.86, Paint()..color = base);

    final path = morph.toPath(
      progress: progress,
      rotationPivotX: 0.5,
      rotationPivotY: 0.5,
    );
    final bounds = path.getBounds();
    final target = radius * 1.25 * scale;
    final ratio = target / math.max(bounds.width, bounds.height);
    final matrix = Matrix4.identity()
      ..translateByDouble(center.dx, center.dy, 0, 1)
      ..rotateZ(rotation)
      ..scaleByDouble(ratio, ratio, 1, 1)
      ..translateByDouble(
        -(bounds.left + bounds.width / 2),
        -(bounds.top + bounds.height / 2),
        0,
        1,
      );
    final transformed = path.transform(matrix.storage);
    canvas.drawPath(transformed, Paint()..color = primary);
  }

  @override
  bool shouldRepaint(covariant _LoadingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.rotation != rotation ||
        oldDelegate.scale != scale;
  }
}

class _M3ELoadingIndicatorState extends State<M3ELoadingIndicator>
    with SingleTickerProviderStateMixin {
  static final List<RoundedPolygon> _shapes = [
    MaterialShapes.softBurst,
    MaterialShapes.cookie7Sided,
    MaterialShapes.sunny,
    MaterialShapes.clover4Leaf,
    MaterialShapes.softBurst,
  ];
  late final AnimationController _controller;
  late final List<Morph> _morphs;
  bool _animating = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    if (motion.eInk) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          border: Border.all(color: colors.outline, width: 1.5),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          '加载中…',
          style: context.textTheme.labelSmall?.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }
    final primary = widget.color ?? colors.primary;
    final base = widget.baseColor ?? colors.secondaryContainer;
    if (!motion.enabled) {
      return Semantics(
        label: '加载中',
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: CustomPaint(
            painter: _LoadingPainter(
              morph: _morphs.first,
              progress: 0,
              rotation: 0,
              scale: 1,
              primary: primary,
              base: base,
            ),
          ),
        ),
      );
    }
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          final phase = t * _morphs.length;
          final index = phase.floor().clamp(0, _morphs.length - 1);
          final local = phase - index;
          final eased = Curves.easeInOut.transform(local);
          final morph = _morphs[index];
          return CustomPaint(
            painter: _LoadingPainter(
              morph: morph,
              progress: eased,
              rotation: t * math.pi * 2,
              scale: 0.86 + 0.14 * math.sin(t * math.pi * 2),
              primary: primary,
              base: base,
            ),
          );
        },
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = context.m3eMotion;
    final shouldAnimate = motion.enabled && !motion.eInk;
    if (shouldAnimate && !_animating) {
      _controller.repeat();
      _animating = true;
    } else if (!shouldAnimate && _animating) {
      _controller.stop();
      _animating = false;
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
      duration: const Duration(milliseconds: 2600),
    );
    _morphs = [
      for (var i = 0; i < _shapes.length - 1; i++)
        Morph(_shapes[i], _shapes[i + 1]),
    ];
  }
}

class _M3EWavyProgressIndicatorState extends State<M3EWavyProgressIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _animating = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final color = widget.color ?? colors.primary;
    if (motion.eInk) {
      final value = widget.value;
      return SizedBox(
        height: 8,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final ratio = value == null ? 0.5 : value.clamp(0.0, 1.0);
            return Stack(
              children: [
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: colors.outline, width: 1),
                  ),
                ),
                Container(
                  width: constraints.maxWidth * ratio,
                  color: colors.onSurface,
                ),
              ],
            );
          },
        ),
      );
    }
    if (!motion.enabled) {
      final ratio = (widget.value ?? 0.5).clamp(0.0, 1.0);
      return Semantics(
        label: '进度',
        value: '${(ratio * 100).round()}%',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: widget.height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: colors.surfaceContainerHighest),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: ratio,
                  child: ColoredBox(color: color),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: _WavyPainter(
              value: widget.value,
              phase: _controller.value,
              color: color,
              trackColor: colors.surfaceContainerHighest,
            ),
          );
        },
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = context.m3eMotion;
    final shouldAnimate = motion.enabled && !motion.eInk;
    if (shouldAnimate && !_animating) {
      _controller.repeat();
      _animating = true;
    } else if (!shouldAnimate && _animating) {
      _controller.stop();
      _animating = false;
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
      duration: const Duration(milliseconds: 1100),
    );
  }
}

class _WavyPainter extends CustomPainter {
  final double? value;
  final double phase;
  final Color color;
  final Color trackColor;

  _WavyPainter({
    required this.value,
    required this.phase,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centerY = size.height / 2;
    final trackPaint = Paint()..color = trackColor;
    final radius = Radius.circular(size.height / 4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, centerY - 2, size.width, 4),
        radius,
      ),
      trackPaint,
    );

    final double fraction;
    final double amplitude;
    if (value != null) {
      fraction = value!.clamp(0.0, 1.0);
      amplitude = 4;
    } else {
      // 不确定进度：一个宽度约 36% 的波浪片段循环移动。
      final sweep = (phase * 1.6) % 1.0;
      fraction = 0.36;
      amplitude = 4;
      final start = sweep * (1.0 + fraction) - fraction;
      _drawWave(
        canvas,
        size,
        centerY,
        start,
        start + fraction,
        amplitude,
        true,
      );
      return;
    }
    if (fraction <= 0) return;
    _drawWave(canvas, size, centerY, 0, fraction, amplitude, false);
  }

  @override
  bool shouldRepaint(covariant _WavyPainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.phase != phase ||
        oldDelegate.color != color;
  }

  void _drawWave(
    Canvas canvas,
    Size size,
    double centerY,
    double startFraction,
    double endFraction,
    double amplitude,
    bool indeterminate,
  ) {
    final startX = startFraction * size.width;
    final endX = endFraction * size.width;
    final path = Path();
    final waveWidth = 28.0;
    final shift = phase * waveWidth * 2;
    var first = true;
    for (var x = startX; x <= endX; x += 2) {
      final y =
          centerY +
          math.sin(((x + shift) / waveWidth) * math.pi * 2) * amplitude;
      if (first) {
        path.moveTo(x, y);
        first = false;
      } else {
        path.lineTo(x, y);
      }
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (indeterminate) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, size.width, size.height));
      canvas.drawPath(path, paint);
      canvas.restore();
    } else {
      canvas.drawPath(path, paint);
      canvas.drawCircle(Offset(endX, centerY), 3.5, Paint()..color = color);
    }
  }
}
