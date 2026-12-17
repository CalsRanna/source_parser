import 'package:flutter/material.dart';
import 'package:wick/design/design.dart';

class ReaderCacheIndicatorView extends StatelessWidget {
  final double progress;
  const ReaderCacheIndicatorView({super.key, required this.progress});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final ratio = progress.clamp(0.0, 1.0);
    return Container(
      width: 12,
      height: 160,
      alignment: Alignment.bottomCenter,
      decoration: BoxDecoration(
        color: motion.eInk ? colors.surface : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(9999),
        border: motion.eInk ? Border.all(color: colors.outline) : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: AnimatedFractionallySizedBox(
        duration: motion.fastDuration,
        curve: motion.fastSpatialCurve,
        alignment: Alignment.bottomCenter,
        heightFactor: ratio,
        widthFactor: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.primary,
            borderRadius: BorderRadius.circular(9999),
          ),
        ),
      ),
    );
  }
}
