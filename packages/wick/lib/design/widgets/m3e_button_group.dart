import 'package:flutter/material.dart';
import 'package:motor/motor.dart';

import '../components/m3e_focus_ring.dart';
import '../components/m3e_ink_well.dart';
import '../foundation/m3e_color_tokens.dart';
import '../foundation/m3e_context_ext.dart';
import '../foundation/m3e_haptics.dart';
import '../foundation/m3e_shapes.dart';

/// Connected Button Group（DESIGN.md §7.4）：互斥视图切换，
/// 选中项经 defaultSpatial 弹簧形变为药丸，按压经 fastSpatial 弹簧收窄。
class M3EButtonGroup<T> extends StatelessWidget {
  final List<M3EButtonGroupItem<T>> items;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool expanded;
  final double height;
  final bool compact;

  const M3EButtonGroup({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
    this.expanded = false,
    this.height = 44,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final row = Row(
      mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
      children: [
        for (var i = 0; i < items.length; i++)
          if (expanded)
            Expanded(
              child: _M3EButtonGroupButton<T>(
                item: items[i],
                selected: items[i].value == selected,
                index: i,
                count: items.length,
                height: height,
                compact: compact,
                onTap: () {
                  M3EHaptics.selection();
                  onChanged(items[i].value);
                },
              ),
            )
          else
            _M3EButtonGroupButton<T>(
              item: items[i],
              selected: items[i].value == selected,
              index: i,
              count: items.length,
              height: height,
              compact: compact,
              onTap: () {
                M3EHaptics.selection();
                onChanged(items[i].value);
              },
            ),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: motion.eInk ? colors.surface : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(M3ERadius.full),
        border: motion.eInk ? Border.all(color: colors.outline) : null,
      ),
      child: row,
    );
  }
}

class _M3EButtonGroupButton<T> extends StatefulWidget {
  final M3EButtonGroupItem<T> item;
  final bool selected;
  final int index;
  final int count;
  final double height;
  final bool compact;
  final VoidCallback onTap;

  const _M3EButtonGroupButton({
    required this.item,
    required this.selected,
    required this.index,
    required this.count,
    required this.height,
    required this.compact,
    required this.onTap,
  });

  @override
  State<_M3EButtonGroupButton<T>> createState() =>
      _M3EButtonGroupButtonState<T>();
}

class _M3EButtonGroupButtonState<T> extends State<_M3EButtonGroupButton<T>> {
  bool _pressed = false;
  bool _focused = false;

  BorderRadius get _unselectedShape {
    if (widget.count == 1) {
      return BorderRadius.circular(M3ERadius.full);
    }
    if (widget.index == 0) {
      return BorderRadius.only(
        topLeft: const Radius.circular(M3ERadius.full),
        bottomLeft: const Radius.circular(M3ERadius.full),
        topRight: const Radius.circular(M3ERadius.small),
        bottomRight: const Radius.circular(M3ERadius.small),
      );
    }
    if (widget.index == widget.count - 1) {
      return BorderRadius.only(
        topLeft: const Radius.circular(M3ERadius.small),
        bottomLeft: const Radius.circular(M3ERadius.small),
        topRight: const Radius.circular(M3ERadius.full),
        bottomRight: const Radius.circular(M3ERadius.full),
      );
    }
    return BorderRadius.circular(M3ERadius.small);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final isSelected = widget.selected;
    final selectedBg = motion.eInk ? colors.surface : colors.secondaryContainer;
    final selectedFg = motion.eInk
        ? colors.onSurface
        : colors.onSecondaryContainer;
    final unselectedFg = colors.onSurfaceVariant;
    final baseStyle = widget.compact
        ? context.m3eText.labelSmallEmphasized
        : context.m3eText.labelMediumEmphasized;
    final unselectedShape = _unselectedShape;
    final selectedShape = BorderRadius.circular(M3ERadius.full);
    final pressedShape = BorderRadius.circular(M3ERadius.extraSmall);
    final showFocus = showM3EFocusRing(_focused);

    return Semantics(
      button: true,
      selected: isSelected,
      label: widget.item.tooltip ?? widget.item.label,
      child: SingleMotionBuilder(
        motion: motion.defaultSpatial,
        value: isSelected ? 1.0 : 0.0,
        active: motion.enabled,
        builder: (context, selectedT, _) {
          final selectedProgress = selectedT.clamp(0.0, 1.0);
          final restingShape = BorderRadius.lerp(
            unselectedShape,
            selectedShape,
            selectedProgress,
          )!;
          final bg = Color.lerp(
            M3EColorTokens.transparent,
            selectedBg,
            selectedProgress,
          )!;
          final fg = Color.lerp(unselectedFg, selectedFg, selectedProgress)!;
          return SingleMotionBuilder(
            motion: motion.fastSpatial,
            value: _pressed && motion.enabled ? 1.0 : 0.0,
            active: motion.enabled,
            builder: (context, pressedT, child) {
              final pressedProgress = pressedT.clamp(0.0, 1.0);
              final shape = BorderRadius.lerp(
                restingShape,
                pressedShape,
                pressedProgress,
              )!;
              return M3EFocusRing(
                focused: showFocus,
                borderRadius: shape,
                child: Material(
                  color: bg,
                  borderRadius: shape,
                  clipBehavior: Clip.antiAlias,
                  child: M3EInkWell(
                    onTap: widget.onTap,
                    onHighlightChanged: (pressed) {
                      if (pressed == _pressed) return;
                      setState(() => _pressed = pressed);
                    },
                    onFocusChange: (focused) {
                      if (focused == _focused) return;
                      setState(() => _focused = focused);
                    },
                    showFocusRing: false,
                    borderRadius: shape,
                    stateLayerColor: fg,
                    child: Container(
                      height: widget.height,
                      padding: EdgeInsets.symmetric(
                        horizontal: widget.compact ? 8 : 12,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: shape,
                        border: motion.eInk && isSelected
                            ? Border.all(color: colors.onSurface, width: 1.5)
                            : null,
                      ),
                      child: child!,
                    ),
                  ),
                ),
              );
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.item.icon != null) ...[
                  Icon(widget.item.icon, size: 16, color: fg),
                  const SizedBox(width: 4),
                ],
                Text(
                  widget.item.label,
                  style: baseStyle.copyWith(color: fg),
                  maxLines: 1,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class M3EButtonGroupItem<T> {
  final T value;
  final String label;
  final IconData? icon;
  final String? tooltip;

  const M3EButtonGroupItem({
    required this.value,
    required this.label,
    this.icon,
    this.tooltip,
  });
}

class M3EColorTokensTransparent {
  static const Color transparent = Color(0x00000000);
}
