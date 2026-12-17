import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_new_shapes/material_new_shapes.dart';

import '../foundation/m3e_context_ext.dart';
import '../foundation/m3e_shapes.dart';

/// 统一的空状态（DESIGN.md §7.9）：
/// 表达性形状底托 + 图标 + 主副文案 + 可选行动按钮。
class M3EEmptyState extends StatelessWidget {
  final String title;

  final String? subtitle;
  final IconData icon;
  final Widget? action;
  final M3EExpressiveShape shape;
  const M3EEmptyState({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = HugeIcons.strokeRoundedInbox,
    this.action,
    this.shape = M3EExpressiveShape.clover,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final polygon = context.m3eShapes.polygon(shape);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 96,
              height: 96,
              child: CustomPaint(
                painter: _EmptyArtPainter(
                  polygon: polygon,
                  fill: colors.secondaryContainer,
                  stroke: motion.eInk ? colors.outline : null,
                ),
                child: Center(
                  child: Icon(
                    icon,
                    size: 32,
                    color: colors.onSecondaryContainer,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: context.m3eText.titleMediumEmphasized.copyWith(
                color: colors.onSurface,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: context.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

class _EmptyArtPainter extends CustomPainter {
  final RoundedPolygon polygon;
  final Color fill;
  final Color? stroke;

  _EmptyArtPainter({required this.polygon, required this.fill, this.stroke});

  @override
  void paint(Canvas canvas, Size size) {
    final raw = polygon.toPath();
    final bounds = raw.getBounds();
    final sx = (size.width - 8) / bounds.width;
    final sy = (size.height - 8) / bounds.height;
    final matrix = Matrix4.identity()
      ..translateByDouble(4, 4, 0, 1)
      ..scaleByDouble(sx, sy, 1, 1)
      ..translateByDouble(-bounds.left, -bounds.top, 0, 1);
    final path = raw.transform(matrix.storage);
    canvas.drawPath(path, Paint()..color = fill);
    if (stroke != null) {
      canvas.drawPath(
        path,
        Paint()
          ..color = stroke!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EmptyArtPainter oldDelegate) {
    return oldDelegate.polygon != polygon ||
        oldDelegate.fill != fill ||
        oldDelegate.stroke != stroke;
  }
}
