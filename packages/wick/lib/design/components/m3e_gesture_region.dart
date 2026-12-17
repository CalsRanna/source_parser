import 'package:flutter/material.dart';

/// 设计系统封装的低层手势区域：用于拖拽/滑动等连续手势控件
/// （翻页、取色滑块等），普通点击请使用 InkWell / 原生按钮。
class M3EGestureRegion extends StatelessWidget {
  final Widget child;

  final GestureTapCallback? onTap;
  final GestureTapUpCallback? onTapUp;
  final GestureTapDownCallback? onTapDown;
  final GestureDragUpdateCallback? onPanUpdate;
  final GestureLongPressCallback? onLongPress;
  final GestureDragStartCallback? onHorizontalDragStart;
  final GestureDragUpdateCallback? onHorizontalDragUpdate;
  final GestureDragEndCallback? onHorizontalDragEnd;
  const M3EGestureRegion({
    super.key,
    required this.child,
    this.onTap,
    this.onTapUp,
    this.onTapDown,
    this.onPanUpdate,
    this.onLongPress,
    this.onHorizontalDragStart,
    this.onHorizontalDragUpdate,
    this.onHorizontalDragEnd,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onTapUp: onTapUp,
      onTapDown: onTapDown,
      onPanUpdate: onPanUpdate,
      onLongPress: onLongPress,
      onHorizontalDragStart: onHorizontalDragStart,
      onHorizontalDragUpdate: onHorizontalDragUpdate,
      onHorizontalDragEnd: onHorizontalDragEnd,
      child: child,
    );
  }
}
