import 'package:flutter/material.dart';
import 'package:motor/motor.dart';

import '../foundation/m3e_context_ext.dart';
import '../foundation/m3e_shapes.dart';
import 'm3e_loading_indicator.dart';

/// 表达性下拉刷新指示器（参考 Google Photos 的 M3E 刷新体验）：
/// 使用原生 `RefreshIndicator.noSpinner` 处理手势，顶部以弹性浮层展示
/// `M3ELoadingIndicator`（异形变形加载器）；E-Ink / 减弱动画自动静止。
class M3ERefreshIndicator extends StatefulWidget {
  final Future<void> Function() onRefresh;
  final Widget child;

  /// 相对顶部安全区的额外偏移。
  final double edgeOffset;

  const M3ERefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
    this.edgeOffset = 0,
  });

  @override
  State<M3ERefreshIndicator> createState() => _M3ERefreshIndicatorState();
}

class _M3ERefreshIndicatorState extends State<M3ERefreshIndicator> {
  RefreshIndicatorStatus? _status;

  bool get _visible =>
      _status != null &&
      _status != RefreshIndicatorStatus.done &&
      _status != RefreshIndicatorStatus.canceled;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final topOffset =
        MediaQuery.paddingOf(context).top + 8 + widget.edgeOffset;
    return Stack(
      children: [
        RefreshIndicator.noSpinner(
          onRefresh: widget.onRefresh,
          onStatusChange: (status) {
            if (!mounted || status == _status) return;
            setState(() => _status = status);
            if (status == RefreshIndicatorStatus.done ||
                status == RefreshIndicatorStatus.canceled) {
              // RefreshIndicator 内部复位为 null 时不回调 onStatusChange，
              // 在淡出后主动卸载加载器，避免隐藏时仍持续动画。
              Future<void>.delayed(const Duration(milliseconds: 240), () {
                if (!mounted || _status != status) return;
                setState(() => _status = null);
              });
            }
          },
          child: widget.child,
        ),
        if (_status != null)
          Positioned(
            top: topOffset,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: SingleMotionBuilder(
                  motion: motion.fastSpatial,
                  value: _visible ? 1.0 : 0.0,
                  active: motion.enabled,
                  builder: (context, t, child) {
                    return Opacity(
                      opacity: t.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, (1 - t) * -24),
                        child: child,
                      ),
                    );
                  },
                  child: ExcludeSemantics(
                    excluding: !_visible,
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      label: '正在刷新',
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: motion.eInk
                              ? colors.surface
                              : colors.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(M3ERadius.full),
                          border: motion.eInk
                              ? Border.all(color: colors.outline)
                              : null,
                        ),
                        child: const M3ELoadingIndicator(size: 32),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
