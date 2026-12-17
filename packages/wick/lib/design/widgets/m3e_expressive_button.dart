import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:motor/motor.dart';

import '../components/m3e_focus_ring.dart';
import '../components/m3e_ink_well.dart';
import '../foundation/m3e_context_ext.dart';
import '../foundation/m3e_shapes.dart';

enum M3EButtonVariant { filled, tonal, outlined, text, danger, dangerTonal }

/// 支持按压圆角形变的 M3E 按钮（DESIGN.md §4.2 / §7.4），
/// 形变与缩放由 fastSpatial 弹簧物理驱动，可中断并自动响应减弱动画。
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
  bool _focused = false;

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

    final showFocus = showM3EFocusRing(_focused);
    final textStyle =
        (widget.large
                ? context.m3eText.labelLargeEmphasized.copyWith(fontSize: 15)
                : context.m3eText.labelLargeEmphasized)
            .copyWith(color: fg);
    final content = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: widget.variant == M3EButtonVariant.text ? 12 : 20,
      ),
      child: Center(
        child: Row(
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
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: !disabled,
      label: widget.label,
      child: SingleMotionBuilder(
        motion: motion.fastSpatial,
        value: _pressed && motion.enabled ? 1.0 : 0.0,
        active: motion.enabled,
        builder: (context, t, child) {
          final progress = t.clamp(0.0, 1.0);
          final radius =
              M3ERadius.full + (M3ERadius.medium - M3ERadius.full) * progress;
          final scale = (1 - 0.04 * t).clamp(0.92, 1.02);
          final border = showFocus
              ? Border.all(color: colors.secondary, width: 2)
              : (side == null ? null : Border.fromBorderSide(side));
          return Transform.scale(
            scale: scale,
            child: Container(
              height: widget.height,
              width: widget.expanded ? double.infinity : null,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(radius),
                border: border,
              ),
              clipBehavior: Clip.antiAlias,
              child: M3EInkWell(
                onTap: widget.onPressed,
                onHighlightChanged: (pressed) {
                  if (pressed == _pressed) return;
                  setState(() => _pressed = pressed);
                },
                onFocusChange: (focused) {
                  if (focused == _focused) return;
                  setState(() => _focused = focused);
                },
                showFocusRing: false,
                borderRadius: BorderRadius.circular(radius),
                stateLayerColor: fg,
                child: child!,
              ),
            ),
          );
        },
        child: content,
      ),
    );
  }
}

class _M3ETonalToggleButtonState extends State<M3ETonalToggleButton> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final bg = colors.secondaryContainer;
    final fg = colors.onSecondaryContainer;
    final style = context.m3eText.labelLargeEmphasized.copyWith(color: fg);
    final showFocus = showM3EFocusRing(_focused);
    final content = Padding(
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
          Flexible(child: Text(widget.label, style: style, maxLines: 1)),
        ],
      ),
    );
    return Semantics(
      button: true,
      toggled: widget.selected,
      label: widget.label,
      child: SingleMotionBuilder(
        motion: motion.fastSpatial,
        value: widget.selected ? 1.0 : 0.0,
        active: motion.enabled,
        builder: (context, selectedT, _) {
          final selectedProgress = selectedT.clamp(0.0, 1.0);
          final restingRadius =
              M3ERadius.full +
              (M3ERadius.medium - M3ERadius.full) * selectedProgress;
          return SingleMotionBuilder(
            motion: motion.fastSpatial,
            value: _pressed && motion.enabled ? 1.0 : 0.0,
            active: motion.enabled,
            builder: (context, pressedT, child) {
              final pressedProgress = pressedT.clamp(0.0, 1.0);
              final radius =
                  restingRadius +
                  (M3ERadius.small - restingRadius) * pressedProgress;
              final scale = (1 - 0.05 * pressedT).clamp(0.9, 1.02);
              final borderColor = motion.eInk
                  ? colors.outline
                  : (widget.selected
                        ? colors.onSecondaryContainer.withValues(alpha: 0.3)
                        : bg);
              final border = showFocus
                  ? Border.all(color: colors.secondary, width: 2)
                  : Border.all(color: borderColor, width: 1.5);
              return Transform.scale(
                scale: scale,
                child: Container(
                  height: 48,
                  width: widget.width,
                  decoration: BoxDecoration(
                    color: motion.eInk ? colors.surface : bg,
                    borderRadius: BorderRadius.circular(radius),
                    border: border,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: M3EInkWell(
                    onTap: widget.onPressed,
                    onHighlightChanged: (pressed) {
                      if (pressed == _pressed) return;
                      setState(() => _pressed = pressed);
                    },
                    onFocusChange: (focused) {
                      if (focused == _focused) return;
                      setState(() => _focused = focused);
                    },
                    showFocusRing: false,
                    borderRadius: BorderRadius.circular(radius),
                    stateLayerColor: fg,
                    child: child!,
                  ),
                ),
              );
            },
            child: content,
          );
        },
      ),
    );
  }
}
