import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../components/m3e_ink_well.dart';
import '../foundation/m3e_context_ext.dart';
import '../foundation/m3e_shapes.dart';
import 'm3e_expressive_button.dart';

/// M3E 分裂按钮（DESIGN.md §7.4）：主动作 + 下拉附按钮。
class M3ESplitButton extends StatelessWidget {
  final String label;
  final IconData? leadingIcon;
  final VoidCallback? onPressed;
  final List<M3ESplitMenuItem> menuItems;
  final M3EButtonVariant variant;
  final String menuTooltip;

  const M3ESplitButton({
    super.key,
    required this.label,
    this.leadingIcon,
    this.onPressed,
    required this.menuItems,
    this.variant = M3EButtonVariant.tonal,
    this.menuTooltip = '更多操作',
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final bg = switch (variant) {
      M3EButtonVariant.filled => colors.primary,
      M3EButtonVariant.tonal => colors.secondaryContainer,
      M3EButtonVariant.danger => colors.error,
      M3EButtonVariant.dangerTonal => colors.errorContainer,
      _ => colors.surfaceContainerHigh,
    };
    final fg = switch (variant) {
      M3EButtonVariant.filled => colors.onPrimary,
      M3EButtonVariant.tonal => colors.onSecondaryContainer,
      M3EButtonVariant.danger => colors.onError,
      M3EButtonVariant.dangerTonal => colors.onErrorContainer,
      _ => colors.onSurfaceVariant,
    };
    final style = context.m3eText.labelLargeEmphasized.copyWith(color: fg);
    final shape = StadiumBorder(
      side: variant == M3EButtonVariant.outlined
          ? BorderSide(color: colors.outline)
          : BorderSide.none,
    );
    final main = Material(
      color: bg,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: M3EInkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(M3ERadius.full),
        stateLayerColor: fg,
        child: SizedBox(
          height: 48,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leadingIcon != null) ...[
                  Icon(leadingIcon, size: 20, color: fg),
                  const SizedBox(width: 6),
                ],
                Text(label, style: style),
              ],
            ),
          ),
        ),
      ),
    );
    final menu = MenuAnchor(
      style: MenuStyle(
        alignment: Alignment.bottomRight,
        backgroundColor: WidgetStatePropertyAll(colors.surfaceContainer),
        elevation: const WidgetStatePropertyAll(0),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      menuChildren: [
        for (final item in menuItems)
          MenuItemButton(
            leadingIcon: item.icon == null ? null : Icon(item.icon, size: 20),
            onPressed: item.onSelected,
            child: Text(item.label),
          ),
      ],
      builder: (context, controller, _) {
        return Material(
          color: bg,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: M3EInkWell(
            onTap: () =>
                controller.isOpen ? controller.close() : controller.open(),
            borderRadius: BorderRadius.circular(M3ERadius.full),
            stateLayerColor: fg,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(
                HugeIcons.strokeRoundedArrowDown01,
                size: 20,
                color: fg,
              ),
            ),
          ),
        );
      },
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [main, const SizedBox(width: 2), menu],
    );
  }
}

class M3ESplitMenuItem {
  final IconData? icon;
  final String label;
  final VoidCallback? onSelected;

  const M3ESplitMenuItem({this.icon, required this.label, this.onSelected});
}
