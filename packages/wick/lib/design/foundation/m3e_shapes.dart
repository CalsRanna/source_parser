import 'package:flutter/material.dart';
import 'package:material_new_shapes/material_new_shapes.dart';

/// DESIGN.md §4.3 允许的 5 种表达性形状（由 material_new_shapes 提供）。
enum M3EExpressiveShape { burst, cookie, clover, sunny, square }

/// 圆角尺寸工具，供无法直接使用 ThemeExtension 的场景引用。
class M3ERadius {
  static const double none = 0;
  static const double extraSmall = 4;
  static const double small = 8;
  static const double medium = 12;
  static const double large = 16;
  static const double largeIncreased = 20;
  static const double extraLarge = 28;
  static const double full = 9999;

  static const BorderRadius segmentedFirst = BorderRadius.only(
    topLeft: Radius.circular(largeIncreased),
    topRight: Radius.circular(largeIncreased),
    bottomLeft: Radius.circular(extraSmall),
    bottomRight: Radius.circular(extraSmall),
  );

  static const BorderRadius segmentedMiddle = BorderRadius.all(
    Radius.circular(extraSmall),
  );

  static const BorderRadius segmentedLast = BorderRadius.only(
    topLeft: Radius.circular(extraSmall),
    topRight: Radius.circular(extraSmall),
    bottomLeft: Radius.circular(largeIncreased),
    bottomRight: Radius.circular(largeIncreased),
  );

  static const BorderRadius segmentedSingle = BorderRadius.all(
    Radius.circular(largeIncreased),
  );

  static const BorderRadius segmentedSelected = BorderRadius.all(
    Radius.circular(large),
  );

  /// 根据分组内索引返回对应的圆角（DESIGN.md §7.3）。
  static BorderRadius forIndex(int index, int count) {
    if (count <= 1) return segmentedSingle;
    if (index == 0) return segmentedFirst;
    if (index == count - 1) return segmentedLast;
    return segmentedMiddle;
  }
}

/// 将任意子组件裁剪为表达性形状。
class M3EShapeClip extends StatelessWidget {
  final M3EExpressiveShape shape;
  final Widget child;

  const M3EShapeClip({super.key, required this.shape, required this.child});

  @override
  Widget build(BuildContext context) {
    final shapes = context.m3eShapes;
    return ClipPath(
      clipper: _PolygonClipper(shapes.polygon(shape)),
      child: child,
    );
  }
}

/// 8 级圆角标尺与表达性形状工具（ThemeExtension 承载 Shape Scale）。
class M3EShapes extends ThemeExtension<M3EShapes> {
  const M3EShapes();

  double get extraLarge => 28;
  BorderRadius get extraLargeRadius => BorderRadius.circular(extraLarge);
  double get extraSmall => 4;
  BorderRadius get extraSmallRadius => BorderRadius.circular(extraSmall);
  double get full => 9999;
  BorderRadius get fullRadius => BorderRadius.circular(full);
  double get large => 16;
  double get largeIncreased => 20;

  BorderRadius get largeIncreasedRadius =>
      BorderRadius.circular(largeIncreased);
  BorderRadius get largeRadius => BorderRadius.circular(large);
  double get medium => 12;
  BorderRadius get mediumRadius => BorderRadius.circular(medium);
  double get none => 0;
  double get small => 8;
  BorderRadius get smallRadius => BorderRadius.circular(small);

  @override
  M3EShapes copyWith() => const M3EShapes();

  @override
  M3EShapes lerp(M3EShapes? other, double t) => this;

  Morph morph(M3EExpressiveShape from, M3EExpressiveShape to) {
    return Morph(polygon(from), polygon(to));
  }

  Path path(M3EExpressiveShape shape, Size size) {
    final raw = polygon(shape).toPath();
    final bounds = raw.getBounds();
    final sx = size.width / bounds.width;
    final sy = size.height / bounds.height;
    final matrix = Matrix4.identity()
      ..scaleByDouble(sx, sy, 1, 1)
      ..translateByDouble(-bounds.left, -bounds.top, 0, 1);
    return raw.transform(matrix.storage);
  }

  RoundedPolygon polygon(M3EExpressiveShape shape) {
    return switch (shape) {
      M3EExpressiveShape.burst => MaterialShapes.softBurst,
      M3EExpressiveShape.cookie => MaterialShapes.cookie7Sided,
      M3EExpressiveShape.clover => MaterialShapes.clover4Leaf,
      M3EExpressiveShape.sunny => MaterialShapes.sunny,
      M3EExpressiveShape.square => MaterialShapes.square,
    };
  }
}

class _PolygonClipper extends CustomClipper<Path> {
  final RoundedPolygon polygon;
  _PolygonClipper(this.polygon);

  @override
  Path getClip(Size size) {
    final raw = polygon.toPath();
    final bounds = raw.getBounds();
    final sx = size.width / bounds.width;
    final sy = size.height / bounds.height;
    final matrix = Matrix4.identity()
      ..scaleByDouble(sx, sy, 1, 1)
      ..translateByDouble(-bounds.left, -bounds.top, 0, 1);
    return raw.transform(matrix.storage);
  }

  @override
  bool shouldReclip(covariant _PolygonClipper oldClipper) =>
      oldClipper.polygon != polygon;
}

/// 便捷访问 `context.m3eShapes`。
extension M3EShapesContext on BuildContext {
  M3EShapes get m3eShapes =>
      Theme.of(this).extension<M3EShapes>() ?? const M3EShapes();
}
