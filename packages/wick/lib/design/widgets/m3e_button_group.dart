import 'package:flutter/material.dart';

import '../foundation/m3e_context_ext.dart';

/// Connected Button Group（DESIGN.md §7.4）：互斥视图切换，选中项形变为药丸。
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
            Expanded(child: _buildItem(context, items[i], i))
          else
            _buildItem(context, items[i], i),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: motion.eInk ? colors.surface : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(9999),
        border: motion.eInk ? Border.all(color: colors.outline) : null,
      ),
      child: row,
    );
  }

  Widget _buildItem(
    BuildContext context,
    M3EButtonGroupItem<T> item,
    int index,
  ) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final isSelected = item.value == selected;
    final isFirst = index == 0;
    final isLast = index == items.length - 1;
    final outerRadius = isFirst && isLast ? const Radius.circular(9999) : null;

    BorderRadius shape;
    if (isSelected) {
      shape = BorderRadius.circular(9999);
    } else if (items.length == 1) {
      shape = BorderRadius.circular(9999);
    } else if (isFirst) {
      shape = const BorderRadius.only(
        topLeft: Radius.circular(9999),
        bottomLeft: Radius.circular(9999),
        topRight: Radius.circular(8),
        bottomRight: Radius.circular(8),
      );
    } else if (isLast) {
      shape = const BorderRadius.only(
        topLeft: Radius.circular(8),
        bottomLeft: Radius.circular(8),
        topRight: Radius.circular(9999),
        bottomRight: Radius.circular(9999),
      );
    } else {
      shape = BorderRadius.circular(8);
    }
    if (outerRadius != null && !isSelected) {
      shape = BorderRadius.all(outerRadius);
    }

    final bg = isSelected
        ? (motion.eInk ? colors.surface : colors.secondaryContainer)
        : colors.surface.withValues(alpha: 0);
    final fg = isSelected
        ? (motion.eInk ? colors.onSurface : colors.onSecondaryContainer)
        : colors.onSurfaceVariant;
    final style =
        (compact
                ? context.m3eText.labelSmallEmphasized
                : context.m3eText.labelMediumEmphasized)
            .copyWith(color: fg);
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (item.icon != null) ...[
          Icon(item.icon, size: 16, color: fg),
          const SizedBox(width: 4),
        ],
        Text(item.label, style: style, maxLines: 1),
      ],
    );
    final button = Semantics(
      button: true,
      selected: isSelected,
      label: item.tooltip ?? item.label,
      child: Material(
        color: M3EColorTokensTransparent.transparent,
        child: InkWell(
          onTap: () => onChanged(item.value),
          borderRadius: shape,
          child: AnimatedContainer(
            duration: motion.fastDuration,
            curve: motion.fastSpatialCurve,
            height: height,
            padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: shape,
              border: motion.eInk && isSelected
                  ? Border.all(color: colors.onSurface, width: 1.5)
                  : null,
            ),
            child: child,
          ),
        ),
      ),
    );
    if (expanded) return button;
    return button;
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
