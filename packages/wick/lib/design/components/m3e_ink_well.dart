import 'package:flutter/material.dart';

/// 统一的点击区域：自动提供透明 Material 祖先，保证 InkWell 状态层可用。
class M3EInkWell extends StatelessWidget {
  const M3EInkWell({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onTapUp,
    this.borderRadius,
  });

  final Widget child;
  final GestureTapCallback? onTap;
  final GestureLongPressCallback? onLongPress;
  final GestureTapUpCallback? onTapUp;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        onTapUp: onTapUp,
        borderRadius: borderRadius,
        child: child,
      ),
    );
  }
}
