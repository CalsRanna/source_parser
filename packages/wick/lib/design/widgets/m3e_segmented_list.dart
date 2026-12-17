import 'package:flutter/material.dart';
import 'package:motor/motor.dart';

import '../foundation/m3e_color_tokens.dart';
import '../foundation/m3e_context_ext.dart';
import '../components/m3e_focus_ring.dart';
import '../components/m3e_ink_well.dart';
import '../foundation/m3e_shapes.dart';

class M3EBadge extends StatelessWidget {
  final String label;
  final M3EBadgeTone tone;
  final bool tiny;
  final Widget? leadingIcon;

  const M3EBadge(
    this.label, {
    super.key,
    this.tone = M3EBadgeTone.tertiary,
    this.tiny = false,
    this.leadingIcon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    late final Color bg;
    late final Color fg;
    switch (tone) {
      case M3EBadgeTone.primary:
        bg = colors.primaryContainer;
        fg = colors.onPrimaryContainer;
      case M3EBadgeTone.secondary:
        bg = colors.secondaryContainer;
        fg = colors.onSecondaryContainer;
      case M3EBadgeTone.tertiary:
        bg = colors.tertiaryContainer;
        fg = colors.onTertiaryContainer;
      case M3EBadgeTone.error:
        bg = colors.errorContainer;
        fg = colors.onErrorContainer;
      case M3EBadgeTone.neutral:
        bg = motion.eInk ? colors.surface : colors.surfaceContainerHigh;
        fg = colors.onSurfaceVariant;
    }
    final style =
        (tiny
                ? context.m3eText.labelSmallEmphasized
                : context.m3eText.labelMediumEmphasized)
            .copyWith(color: fg);
    return Container(
      height: tiny ? 18 : 22,
      padding: EdgeInsets.symmetric(horizontal: tiny ? 6 : 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(9999),
        border: motion.eInk ? Border.all(color: colors.outline) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leadingIcon != null) ...[
            IconTheme.merge(
              data: IconThemeData(color: fg, size: 14),
              child: leadingIcon!,
            ),
            const SizedBox(width: 4),
          ],
          Text(label, style: style, maxLines: 1),
        ],
      ),
    );
  }
}

/// 胶囊/徽章（Badge 等价物，带 Emphasized 文字）。
enum M3EBadgeTone { primary, secondary, tertiary, neutral, error }

/// 设计规范眉标（labelLargeEmphasized + primary）。
class M3ESectionLabel extends StatelessWidget {
  final String label;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  const M3ESectionLabel(this.label, {super.key, this.trailing, this.padding});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final style = context.m3eText.labelLargeEmphasized.copyWith(
      color: colors.primary,
      letterSpacing: 0.3,
    );
    return Padding(
      padding:
          padding ??
          EdgeInsets.fromLTRB(
            context.m3eHorizontalPadding,
            18,
            context.m3eHorizontalPadding,
            8,
          ),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// 列表项统一的前置圆形图标底托（seg-lead）。
class M3ESegmentedLead extends StatelessWidget {
  final IconData icon;
  final bool selected;
  final double size;

  const M3ESegmentedLead({
    super.key,
    required this.icon,
    this.selected = false,
    this.size = 38,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final fg = selected ? colors.onSecondaryContainer : colors.onSurfaceVariant;
    final bg = selected
        ? M3EColorTokens.applyOpacity(colors.onSecondaryContainer, 0.14)
        : (motion.eInk
              ? M3EColorTokens.transparent
              : M3EColorTokens.applyOpacity(colors.onSurface, 0.05));
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Icon(icon, size: 20, color: fg),
    );
  }
}

/// M3E 分组圆角列表（DESIGN.md §7.3）：2dp 间隙 + 20/4dp 圆角 + 选中 16dp。
class M3ESegmentedListSection extends StatelessWidget {
  final String? label;
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;
  final double spacing;

  const M3ESegmentedListSection({
    super.key,
    this.label,
    required this.children,
    this.padding,
    this.spacing = 2,
  });

  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[];
    final count = children.length;
    for (var i = 0; i < count; i++) {
      final child = children[i];
      BorderRadius radius;
      if (count == 1) {
        radius = M3ERadius.segmentedSingle;
      } else if (i == 0) {
        radius = M3ERadius.segmentedFirst;
      } else if (i == count - 1) {
        radius = M3ERadius.segmentedLast;
      } else {
        radius = M3ERadius.segmentedMiddle;
      }
      if (child is M3ESegmentedListTile) {
        tiles.add(child._withShape(radius));
      } else {
        tiles.add(ClipRRect(borderRadius: radius, child: child));
      }
    }
    final list = Column(
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) SizedBox(height: spacing),
          tiles[i],
        ],
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null) M3ESectionLabel(label!),
        Padding(
          padding:
              padding ??
              EdgeInsets.symmetric(horizontal: context.m3eHorizontalPadding),
          child: list,
        ),
      ],
    );
  }
}

/// 分组列表项：内置 M3EInkWell 状态层，圆角由所属 Section 计算。
class M3ESegmentedListTile extends StatefulWidget {
  final Widget? leading;
  final Widget? title;
  final String? titleText;
  final Widget? subtitle;
  final String? subtitleText;
  final Widget? trailing;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry? padding;
  final double minHeight;
  final BorderRadius? borderRadius;

  /// 是否显示按压/悬停状态层（默认 true）。
  final bool showInkFeedback;

  const M3ESegmentedListTile({
    super.key,
    this.leading,
    this.title,
    this.titleText,
    this.subtitle,
    this.subtitleText,
    this.trailing,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.padding,
    this.minHeight = 56,
    this.borderRadius,
    this.showInkFeedback = true,
  });

  const M3ESegmentedListTile._shape({
    required BorderRadius borderRadius,
    this.leading,
    this.title,
    this.titleText,
    this.subtitle,
    this.subtitleText,
    this.trailing,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.padding,
    this.minHeight = 56,
    this.showInkFeedback = true,
  }) : borderRadius = borderRadius;

  @override
  State<M3ESegmentedListTile> createState() => _M3ESegmentedListTileState();

  M3ESegmentedListTile _withShape(BorderRadius radius) {
    return M3ESegmentedListTile._shape(
      borderRadius: radius,
      leading: leading,
      title: title,
      titleText: titleText,
      subtitle: subtitle,
      subtitleText: subtitleText,
      trailing: trailing,
      selected: selected,
      onTap: onTap,
      onLongPress: onLongPress,
      padding: padding,
      minHeight: minHeight,
      showInkFeedback: showInkFeedback,
    );
  }
}

/// 通用小卡片容器（大圆角 + Surface 层级 + E-Ink 1dp 描边）；
/// 可点击时支持 fastSpatial 弹簧按压缩放与键盘焦点环。
class M3ESurfaceCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color? color;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;

  const M3ESurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.radius = M3ERadius.largeIncreased,
    this.color,
    this.onTap,
    this.onLongPress,
    this.selected = false,
  });

  @override
  State<M3ESurfaceCard> createState() => _M3ESurfaceCardState();
}

class _M3ESurfaceCardState extends State<M3ESurfaceCard> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final bg =
        widget.color ??
        (widget.selected
            ? colors.secondaryContainer
            : (motion.eInk ? colors.surface : colors.surfaceContainerLow));
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(widget.radius),
      side: motion.eInk
          ? BorderSide(color: colors.outline, width: 1)
          : BorderSide.none,
    );
    final content = Padding(padding: widget.padding, child: widget.child);
    final interactive = widget.onTap != null || widget.onLongPress != null;
    Widget card = Material(
      color: bg,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      child: interactive
          ? M3EInkWell(
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              borderRadius: BorderRadius.circular(widget.radius),
              onHighlightChanged: (pressed) {
                if (pressed == _pressed) return;
                setState(() => _pressed = pressed);
              },
              onFocusChange: (focused) {
                if (focused == _focused) return;
                setState(() => _focused = focused);
              },
              showFocusRing: false,
              stateLayerColor: widget.selected
                  ? colors.onSecondaryContainer
                  : colors.onSurface,
              child: content,
            )
          : content,
    );
    if (interactive) {
      card = M3EFocusRing(
        focused: showM3EFocusRing(_focused),
        borderRadius: BorderRadius.circular(widget.radius),
        child: SingleMotionBuilder(
          motion: motion.fastSpatial,
          value: _pressed && motion.enabled ? 1.0 : 0.0,
          active: motion.enabled,
          builder: (context, t, child) {
            final scale = (1 - 0.015 * t).clamp(0.97, 1.01);
            return Transform.scale(scale: scale, child: child);
          },
          child: card,
        ),
      );
    }
    if (widget.margin != null) {
      return Padding(padding: widget.margin!, child: card);
    }
    return card;
  }
}

class _M3ESegmentedListTileState extends State<M3ESegmentedListTile> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final eInk = motion.eInk;
    final selected = widget.selected;
    final baseRadius = widget.borderRadius ?? M3ERadius.segmentedSingle;
    final foreground = selected
        ? colors.onSecondaryContainer
        : colors.onSurface;
    final secondary = selected
        ? colors.onSecondaryContainer
        : colors.onSurfaceVariant;
    final titleStyle = context.m3eText.titleMediumEmphasized.copyWith(
      color: foreground,
    );
    final subStyle = context.textTheme.bodySmall?.copyWith(color: secondary);

    final hasSubtitle = widget.subtitle != null || widget.subtitleText != null;
    final titleWidget =
        widget.title ?? Text(widget.titleText ?? '', style: titleStyle);
    final subtitleWidget =
        widget.subtitle ??
        (widget.subtitleText != null
            ? Text(widget.subtitleText!, style: subStyle)
            : null);

    Widget content = Row(
      children: [
        if (widget.leading != null) ...[
          widget.leading!,
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              DefaultTextStyle.merge(style: titleStyle, child: titleWidget),
              if (hasSubtitle) ...[
                const SizedBox(height: 2),
                DefaultTextStyle.merge(style: subStyle, child: subtitleWidget!),
              ],
            ],
          ),
        ),
        if (widget.trailing != null) ...[
          const SizedBox(width: 8),
          DefaultTextStyle.merge(
            style: context.textTheme.bodySmall?.copyWith(color: secondary),
            child: IconTheme.merge(
              data: IconThemeData(color: secondary, size: 20),
              child: widget.trailing!,
            ),
          ),
        ],
      ],
    );

    final body = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: hasSubtitle
            ? (widget.minHeight < 72 ? 72 : widget.minHeight)
            : widget.minHeight,
      ),
      child: Padding(
        padding:
            widget.padding ??
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: content,
      ),
    );

    final baseBg = eInk ? colors.surface : colors.surfaceContainerLow;
    final selectedBg = colors.secondaryContainer;
    final showFocus = showM3EFocusRing(_focused);

    return SingleMotionBuilder(
      motion: motion.defaultSpatial,
      value: selected ? 1.0 : 0.0,
      active: motion.enabled,
      builder: (context, selectedT, _) {
        final selectedProgress = selectedT.clamp(0.0, 1.0);
        final radius = BorderRadius.lerp(
          baseRadius,
          M3ERadius.segmentedSelected,
          selectedProgress,
        )!;
        final background = Color.lerp(baseBg, selectedBg, selectedProgress)!;
        return SingleMotionBuilder(
          motion: motion.fastSpatial,
          value: _pressed && motion.enabled ? 1.0 : 0.0,
          active: motion.enabled,
          builder: (context, pressedT, child) {
            final scale = (1 - 0.015 * pressedT).clamp(0.97, 1.01);
            final border = showFocus
                ? Border.all(color: colors.secondary, width: 2)
                : (eInk
                      ? Border.all(
                          color: selected ? colors.onSurface : colors.outline,
                          width: selected ? 1.5 : 1,
                        )
                      : null);
            return Transform.scale(
              scale: scale,
              child: Container(
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: radius,
                  border: border,
                ),
                clipBehavior: Clip.antiAlias,
                child: M3EInkWell(
                  onTap: widget.onTap,
                  onLongPress: widget.onLongPress,
                  showInkFeedback: widget.showInkFeedback,
                  onHighlightChanged: (pressed) {
                    if (pressed == _pressed) return;
                    setState(() => _pressed = pressed);
                  },
                  onFocusChange: (focused) {
                    if (focused == _focused) return;
                    setState(() => _focused = focused);
                  },
                  showFocusRing: false,
                  borderRadius: radius,
                  stateLayerColor: selected
                      ? colors.onSecondaryContainer
                      : colors.onSurface,
                  child: child!,
                ),
              ),
            );
          },
          child: body,
        );
      },
    );
  }
}
