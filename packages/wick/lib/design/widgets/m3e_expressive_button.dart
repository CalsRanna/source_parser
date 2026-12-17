import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../foundation/m3e_context_ext.dart';

enum M3EButtonVariant { filled, tonal, outlined, text, danger, dangerTonal }

/// 支持按压圆角形变的 M3E 按钮（DESIGN.md §4.2 / §7.4）。
class M3EExpressiveButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final IconData? trailingIcon;
  final VoidCallback? onPressed;
  final M3EButtonVariant variant;
  final bool expanded;
  final double height;
  final bool large;

  const M3EExpressiveButton({
    super.key,
    required this.label,
    this.icon,
    this.trailingIcon,
    this.onPressed,
    this.variant = M3EButtonVariant.filled,
    this.expanded = false,
    this.height = 48,
    this.large = false,
  });

  @override
  State<M3EExpressiveButton> createState() => _M3EExpressiveButtonState();
}

/// Toggle Button：未选中为药丸，选中形变为圆角矩形并显示勾号。
class M3ETonalToggleButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final IconData checkedIcon;
  final bool selected;
  final VoidCallback? onPressed;
  final double? width;

  const M3ETonalToggleButton({
    super.key,
    required this.label,
    required this.icon,
    this.checkedIcon = HugeIcons.strokeRoundedTick02,
    required this.selected,
    this.onPressed,
    this.width,
  });

  @override
  State<M3ETonalToggleButton> createState() => _M3ETonalToggleButtonState();
}

class _M3EExpressiveButtonState extends State<M3EExpressiveButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final disabled = widget.onPressed == null;

    Color bg;
    Color fg;
    BorderSide? side;
    switch (widget.variant) {
      case M3EButtonVariant.filled:
        bg = colors.primary;
        fg = colors.onPrimary;
      case M3EButtonVariant.tonal:
        bg = colors.secondaryContainer;
        fg = colors.onSecondaryContainer;
      case M3EButtonVariant.outlined:
        bg = const Color(0x00000000);
        fg = colors.primary;
        side = BorderSide(color: colors.outline);
      case M3EButtonVariant.text:
        bg = const Color(0x00000000);
        fg = colors.primary;
      case M3EButtonVariant.danger:
        bg = colors.error;
        fg = colors.onError;
      case M3EButtonVariant.dangerTonal:
        bg = colors.errorContainer;
        fg = colors.onErrorContainer;
    }
    if (disabled) {
      bg = bg.withValues(alpha: 0.12);
      fg = colors.onSurface.withValues(alpha: 0.38);
      side = side == null
          ? null
          : BorderSide(color: colors.onSurface.withValues(alpha: 0.12));
    }
    if (motion.eInk && bg != const Color(0x00000000)) {
      bg = colors.surface;
      fg = colors.onSurface;
      side ??= BorderSide(color: colors.outline, width: 1.5);
    }

    final radius = _pressed && motion.enabled ? 12.0 : 9999.0;
    final scale = _pressed && motion.enabled ? 0.96 : 1.0;
    final textStyle =
        (widget.large
                ? context.m3eText.labelLargeEmphasized.copyWith(fontSize: 15)
                : context.m3eText.labelLargeEmphasized)
            .copyWith(color: fg);
    final content = Row(
      mainAxisSize: widget.expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[
          Icon(widget.icon, size: 20, color: fg),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            widget.label,
            style: textStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (widget.trailingIcon != null) ...[
          const SizedBox(width: 6),
          Icon(widget.trailingIcon, size: 18, color: fg),
        ],
      ],
    );

    return Semantics(
      button: true,
      enabled: !disabled,
      label: widget.label,
      child: AnimatedScale(
        scale: scale,
        duration: motion.fastDuration,
        curve: motion.fastSpatialCurve,
        child: AnimatedContainer(
          duration: motion.fastDuration,
          curve: motion.fastSpatialCurve,
          height: widget.height,
          width: widget.expanded ? double.infinity : null,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(radius),
            border: side == null ? null : Border.fromBorderSide(side),
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: widget.onPressed,
              onHighlightChanged: (v) => setState(() => _pressed = v),
              borderRadius: BorderRadius.circular(radius),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.variant == M3EButtonVariant.text ? 12 : 20,
                ),
                child: Center(child: content),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _M3ETonalToggleButtonState extends State<M3ETonalToggleButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final radius = _pressed && motion.enabled
        ? 8.0
        : (widget.selected ? 14.0 : 9999.0);
    final bg = colors.secondaryContainer;
    final fg = colors.onSecondaryContainer;
    final style = context.m3eText.labelLargeEmphasized.copyWith(color: fg);
    return Semantics(
      button: true,
      toggled: widget.selected,
      label: widget.label,
      child: AnimatedScale(
        scale: _pressed && motion.enabled ? 0.95 : 1,
        duration: motion.fastDuration,
        curve: motion.fastSpatialCurve,
        child: AnimatedContainer(
          duration: motion.fastDuration,
          curve: motion.fastSpatialCurve,
          height: 48,
          width: widget.width,
          decoration: BoxDecoration(
            color: motion.eInk ? colors.surface : bg,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: motion.eInk
                  ? colors.outline
                  : (widget.selected
                        ? colors.onSecondaryContainer.withValues(alpha: 0.3)
                        : bg),
              width: motion.eInk ? 1.5 : 1.5,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: widget.onPressed,
              onHighlightChanged: (v) => setState(() => _pressed = v),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      widget.selected ? widget.checkedIcon : widget.icon,
                      size: 18,
                      color: fg,
                    ),
                    const SizedBox(width: 6),
                    Text(widget.label, style: style, maxLines: 1),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
