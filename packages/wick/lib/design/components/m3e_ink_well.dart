import 'package:flutter/material.dart';
import 'package:motor/motor.dart';

import '../foundation/m3e_color_tokens.dart';
import '../foundation/m3e_context_ext.dart';
import '../foundation/m3e_shapes.dart';
import 'm3e_focus_ring.dart';

/// 统一的点击区域：提供前景状态层（pressed/focus/hover），保证在不透明
/// 背景（封面图、卡片）之上同样可见；可选弹簧按压缩放、键盘焦点环与
/// 水波纹（默认关闭）。
class M3EInkWell extends StatefulWidget {
  final Widget child;
  final GestureTapCallback? onTap;
  final GestureLongPressCallback? onLongPress;
  final GestureTapUpCallback? onTapUp;
  final BorderRadius? borderRadius;

  /// 按压时沿 fastSpatial 弹簧缩放到的比例（如 0.97），为空则不做缩放。
  final double? pressedScale;

  /// 是否显示状态层（pressed 10% / focus 10% / hover 8%，默认 true）。
  /// 设为 false 时仍保留点击/长按手势，只去掉视觉反馈；E-Ink 下自动关闭。
  final bool showInkFeedback;

  /// 是否额外绘制水波纹（默认 false，仅强调场景开启）。
  final bool showRipple;

  /// 状态层叠加色，默认 `colorScheme.onSurface`；按钮应传入其前景色。
  final Color? stateLayerColor;

  /// 按压状态变化回调（供外部弹簧形变使用）。
  final ValueChanged<bool>? onHighlightChanged;

  /// 焦点变化回调（供外部自定义焦点环使用）。
  final ValueChanged<bool>? onFocusChange;

  /// 是否绘制内置焦点环（默认 true）。
  final bool showFocusRing;

  /// 是否可获取键盘焦点（纯手势热区可设为 false）。
  final bool canRequestFocus;

  const M3EInkWell({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onTapUp,
    this.borderRadius,
    this.pressedScale,
    this.showInkFeedback = true,
    this.showRipple = false,
    this.stateLayerColor,
    this.onHighlightChanged,
    this.onFocusChange,
    this.showFocusRing = true,
    this.canRequestFocus = true,
  });

  @override
  State<M3EInkWell> createState() => _M3EInkWellState();
}

class _M3EInkWellState extends State<M3EInkWell> {
  bool _pressed = false;
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final radius =
        widget.borderRadius ?? BorderRadius.circular(M3ERadius.medium);
    final feedback = widget.showInkFeedback && !motion.eInk;
    final layerBase = widget.stateLayerColor ?? colors.onSurface;
    final focusActive = showM3EFocusRing(_focused);

    Color? stateLayer;
    if (feedback) {
      if (_pressed) {
        stateLayer = M3EColorTokens.applyOpacity(layerBase, 0.10);
      } else if (focusActive) {
        stateLayer = M3EColorTokens.applyOpacity(layerBase, 0.10);
      } else if (_hovered) {
        stateLayer = M3EColorTokens.applyOpacity(layerBase, 0.08);
      }
    }

    final ripple = feedback && widget.showRipple;
    final ink = Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onTapUp: widget.onTapUp,
        canRequestFocus: widget.canRequestFocus,
        borderRadius: radius,
        splashFactory: ripple
            ? InkRipple.splashFactory
            : NoSplash.splashFactory,
        splashColor: ripple
            ? M3EColorTokens.applyOpacity(layerBase, 0.10)
            : Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        onHighlightChanged: (pressed) {
          if (pressed != _pressed) setState(() => _pressed = pressed);
          widget.onHighlightChanged?.call(pressed);
        },
        onHover: (hovered) {
          if (hovered != _hovered) setState(() => _hovered = hovered);
        },
        onFocusChange: (focused) {
          if (focused != _focused) setState(() => _focused = focused);
          widget.onFocusChange?.call(focused);
        },
        child: widget.child,
      ),
    );

    // 状态层绘制在子节点之上，避免被不透明封面/容器遮挡，并随圆角形变同步。
    // 结构始终保持 Stack，避免按压时插入/移除祖先导致 InkWell 手势状态重建。
    final content = Stack(
      fit: StackFit.passthrough,
      children: [
        ink,
        if (stateLayer != null)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: stateLayer,
                  borderRadius: radius,
                ),
              ),
            ),
          ),
      ],
    );

    final scaled = widget.pressedScale == null
        ? content
        : SingleMotionBuilder(
            motion: motion.fastSpatial,
            value: _pressed && motion.enabled ? 1.0 : 0.0,
            active: motion.enabled,
            builder: (context, t, child) {
              final scale = (1 - (1 - widget.pressedScale!) * t).clamp(
                0.9,
                1.02,
              );
              return Transform.scale(scale: scale, child: child);
            },
            child: content,
          );

    return M3EFocusRing(
      focused: widget.showFocusRing && focusActive,
      borderRadius: radius,
      child: scaled,
    );
  }
}
