import 'package:flutter/material.dart';

import '../foundation/m3e_context_ext.dart';

/// 键盘焦点环（DESIGN.md §5.2）：2dp `secondary` 外框，仅在键盘导航焦点时显示。
class M3EFocusRing extends StatelessWidget {
  final bool focused;
  final BorderRadius? borderRadius;
  final Widget child;

  const M3EFocusRing({
    super.key,
    required this.focused,
    this.borderRadius,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (!focused) return child;
    final colors = context.colorScheme;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: borderRadius ?? BorderRadius.circular(9999),
        border: Border.all(color: colors.secondary, width: 2),
      ),
      child: child,
    );
  }
}

/// 仅在键盘/传统焦点模式下显示焦点环（指针点击不显示）。
bool showM3EFocusRing(bool focused) {
  return focused &&
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
}
