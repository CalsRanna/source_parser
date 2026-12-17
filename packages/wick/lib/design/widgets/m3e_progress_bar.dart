import 'package:flutter/material.dart';

import '../foundation/m3e_context_ext.dart';

/// 轻量线性进度条（用于卡片/列表内的进度指示，E-Ink 自动降级为描边实线）。
class M3EProgressBar extends StatelessWidget {
  final double value;
  final double height;
  final Color? color;
  final Color? trackColor;

  const M3EProgressBar({
    super.key,
    required this.value,
    this.height = 4,
    this.color,
    this.trackColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final ratio = value.clamp(0.0, 1.0);
    final track = motion.eInk
        ? colors.surface
        : (trackColor ?? colors.surfaceContainerHighest);
    final active = motion.eInk
        ? colors.onSurface
        : (color ?? colors.primary);
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: track,
          border: motion.eInk
              ? Border.all(color: colors.outline, width: 1)
              : null,
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: AnimatedFractionallySizedBox(
            duration: motion.defaultDuration,
            curve: motion.defaultSpatialCurve,
            alignment: Alignment.centerLeft,
            widthFactor: ratio,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: active,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
