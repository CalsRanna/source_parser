import 'package:flutter/material.dart';
import 'package:material_new_shapes/material_new_shapes.dart';

import '../foundation/m3e_context_ext.dart';
import '../foundation/m3e_shapes.dart';

/// 使用 35 种 M3E 表达性形状裁剪的头像 / 徽章容器（DESIGN.md §4.3）。
class M3EShapeAvatar extends StatelessWidget {
  final M3EExpressiveShape shape;
  final String? text;
  final IconData? icon;
  final double size;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const M3EShapeAvatar({
    super.key,
    this.shape = M3EExpressiveShape.burst,
    this.text,
    this.icon,
    this.size = 40,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final bg = motion.eInk
        ? colors.surface
        : (backgroundColor ?? colors.primaryContainer);
    final fg = motion.eInk
        ? colors.onSurface
        : (foregroundColor ?? colors.onPrimaryContainer);
    final polygon = context.m3eShapes.polygon(shape);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ShapeAvatarPainter(
          polygon: polygon,
          fill: bg,
          stroke: motion.eInk ? colors.outline : null,
          strokeWidth: 1.5,
        ),
        child: Center(
          child: icon != null
              ? Icon(icon, size: (size * 0.5).clamp(14, 32), color: fg)
              : (text != null
                    ? Text(
                        text!,
                        style: context.textTheme.titleSmall?.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w700,
                          fontSize: size * 0.36,
                          height: 1,
                        ),
                      )
                    : const SizedBox()),
        ),
      ),
    );
  }
}

class _ShapeAvatarPainter extends CustomPainter {
  final RoundedPolygon polygon;
  final Color fill;
  final Color? stroke;
  final double strokeWidth;

  _ShapeAvatarPainter({
    required this.polygon,
    required this.fill,
    this.stroke,
    this.strokeWidth = 1.5,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final inset = strokeWidth + 1;
    final target = Rect.fromLTWH(
      inset,
      inset,
      size.width - inset * 2,
      size.height - inset * 2,
    );
    final raw = polygon.toPath();
    final bounds = raw.getBounds();
    final sx = target.width / bounds.width;
    final sy = target.height / bounds.height;
    final matrix = Matrix4.identity()
      ..translateByDouble(target.left, target.top, 0, 1)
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
          ..strokeWidth = strokeWidth,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ShapeAvatarPainter oldDelegate) {
    return oldDelegate.polygon != polygon ||
        oldDelegate.fill != fill ||
        oldDelegate.stroke != stroke;
  }
}
