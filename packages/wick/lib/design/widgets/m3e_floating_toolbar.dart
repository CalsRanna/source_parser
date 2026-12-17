import 'package:flutter/material.dart';

import '../components/m3e_ink_well.dart';
import '../foundation/m3e_context_ext.dart';

/// 悬浮底部工具栏容器（带安全区与居中定位）。
class M3EDock extends StatelessWidget {
  final Widget child;
  final bool animate;

  const M3EDock({super.key, required this.child, this.animate = true});

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        child: child,
      ),
    );
    if (!animate) return content;
    return M3EDockEntrance(child: content);
  }
}

class M3EDockEntrance extends StatefulWidget {
  final Widget child;
  const M3EDockEntrance({super.key, required this.child});

  @override
  State<M3EDockEntrance> createState() => _M3EDockEntranceState();
}

/// 阅读器 / 目录页浮动工具栏（DESIGN.md §7.5）。
///
/// 胶囊容器承载 4 个 48×48 触控区，右侧可选独立 56×56 FAB。
class M3EFloatingToolbar extends StatelessWidget {
  final List<M3EToolbarAction> actions;
  final M3EToolbarFab? fab;
  final bool vibrant;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const M3EFloatingToolbar({
    super.key,
    required this.actions,
    this.fab,
    this.vibrant = false,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final useVibrant = vibrant && !motion.eInk;
    final barBg =
        backgroundColor ??
        (useVibrant ? colors.primaryContainer : colors.surfaceContainerHigh);
    final barFg =
        foregroundColor ??
        (useVibrant ? colors.onPrimaryContainer : colors.onSurfaceVariant);
    final activeBg = useVibrant
        ? colors.onPrimaryContainer.withValues(alpha: 0.16)
        : colors.secondaryContainer;
    final activeFg = useVibrant
        ? colors.onPrimaryContainer
        : colors.onSecondaryContainer;

    final Widget? bar = actions.isEmpty
        ? null
        : Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: motion.eInk ? colors.surface : barBg,
              borderRadius: BorderRadius.circular(9999),
              border: motion.eInk
                  ? Border.all(color: colors.outline, width: 1.5)
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final action in actions)
                  _ToolbarButton(
                    icon: action.icon,
                    label: action.label,
                    selected: action.selected,
                    onTap: action.onTap,
                    foreground: barFg,
                    selectedBackground: activeBg,
                    selectedForeground: activeFg,
                  ),
              ],
            ),
          );

    Widget? fabWidget;
    if (fab != null) {
      final fabBg =
          fab!.backgroundColor ??
          (useVibrant ? colors.tertiaryContainer : colors.primaryContainer);
      final fabFg =
          fab!.foregroundColor ??
          (useVibrant ? colors.onTertiaryContainer : colors.onPrimaryContainer);
      fabWidget = _ToolbarFabButton(
        icon: fab!.icon,
        label: fab!.label,
        onTap: fab!.onTap,
        background: motion.eInk ? colors.surface : fabBg,
        foreground: motion.eInk ? colors.onSurface : fabFg,
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ?bar,
        if (bar != null && fabWidget != null) const SizedBox(width: 8),
        ?fabWidget,
      ],
    );
  }
}

class M3EToolbarAction {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool selected;

  const M3EToolbarAction({
    required this.icon,
    required this.label,
    this.onTap,
    this.selected = false,
  });
}

class M3EToolbarFab {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const M3EToolbarFab({
    required this.icon,
    required this.label,
    this.onTap,
    this.selected = false,
    this.backgroundColor,
    this.foregroundColor,
  });
}

class _M3EDockEntranceState extends State<M3EDockEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _curve;
  bool _initialized = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      child: widget.child,
      builder: (context, child) {
        final t = _curve.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 120),
            child: child,
          ),
        );
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final motion = context.m3eMotion;
    _controller.duration = motion.slowDuration;
    _curve = CurvedAnimation(
      parent: _controller,
      curve: motion.enabled ? motion.slowSpatialCurve : Curves.linear,
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
  }
}

class _ToolbarButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Color foreground;
  final Color selectedBackground;
  final Color selectedForeground;

  const _ToolbarButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.foreground,
    required this.selectedBackground,
    required this.selectedForeground,
  });

  @override
  State<_ToolbarButton> createState() => _ToolbarButtonState();
}

class _ToolbarButtonState extends State<_ToolbarButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final motion = context.m3eMotion;
    final colors = context.colorScheme;
    final fg = widget.selected ? widget.selectedForeground : widget.foreground;
    final radius = _pressed && motion.enabled ? 12.0 : 9999.0;
    return Tooltip(
      message: widget.label,
      child: Semantics(
        button: true,
        label: widget.label,
        selected: widget.selected,
        child: AnimatedScale(
          scale: _pressed && motion.enabled ? 0.9 : 1,
          duration: motion.fastDuration,
          curve: motion.fastSpatialCurve,
          child: AnimatedContainer(
            duration: motion.fastDuration,
            curve: motion.fastSpatialCurve,
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: widget.selected
                  ? (motion.eInk ? colors.surface : widget.selectedBackground)
                  : const Color(0x00000000),
              borderRadius: BorderRadius.circular(radius),
              border: motion.eInk && widget.selected
                  ? Border.all(color: colors.onSurface, width: 1.5)
                  : null,
            ),
            clipBehavior: Clip.antiAlias,
            child: M3EInkWell(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(radius),
              stateLayerColor: fg,
              onHighlightChanged: (v) => setState(() => _pressed = v),
              child: Icon(widget.icon, size: 24, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolbarFabButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color background;
  final Color foreground;

  const _ToolbarFabButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.background,
    required this.foreground,
  });

  @override
  State<_ToolbarFabButton> createState() => _ToolbarFabButtonState();
}

class _ToolbarFabButtonState extends State<_ToolbarFabButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final motion = context.m3eMotion;
    final colors = context.colorScheme;
    final radius = _pressed && motion.enabled ? 12.0 : 16.0;
    return Tooltip(
      message: widget.label,
      child: Semantics(
        button: true,
        label: widget.label,
        child: AnimatedScale(
          scale: _pressed && motion.enabled ? 0.93 : 1,
          duration: motion.fastDuration,
          curve: motion.fastSpatialCurve,
          child: AnimatedContainer(
            duration: motion.fastDuration,
            curve: motion.fastSpatialCurve,
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: widget.background,
              borderRadius: BorderRadius.circular(radius),
              border: motion.eInk
                  ? Border.all(color: colors.outline, width: 1.5)
                  : null,
            ),
            clipBehavior: Clip.antiAlias,
            child: M3EInkWell(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(radius),
              stateLayerColor: widget.foreground,
              onHighlightChanged: (v) => setState(() => _pressed = v),
              child: Icon(widget.icon, size: 24, color: widget.foreground),
            ),
          ),
        ),
      ),
    );
  }
}
