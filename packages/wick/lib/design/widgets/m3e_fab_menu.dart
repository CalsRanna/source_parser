import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../components/m3e_gesture_region.dart';
import '../components/m3e_ink_well.dart';
import '../foundation/m3e_context_ext.dart';
import '../foundation/m3e_shapes.dart';

/// M3E FAB Menu（DESIGN.md §7.4）：主 FAB 展开 2~6 个胶囊动作项 + 遮罩。
class M3EFabMenu extends StatefulWidget {
  final List<M3EFabMenuItem> items;
  final IconData icon;
  final String label;
  final bool open;
  final ValueChanged<bool>? onOpenChanged;

  const M3EFabMenu({
    super.key,
    required this.items,
    this.icon = HugeIcons.strokeRoundedAdd01,
    this.label = '展开操作',
    this.open = false,
    this.onOpenChanged,
  });

  @override
  State<M3EFabMenu> createState() => _M3EFabMenuState();
}

class M3EFabMenuItem {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const M3EFabMenuItem({required this.icon, required this.label, this.onTap});
}

class _FabMenuItemButton extends StatelessWidget {
  final M3EFabMenuItem item;
  final bool visible;
  final int delayMs;
  final VoidCallback onTap;

  const _FabMenuItemButton({
    required this.item,
    required this.visible,
    required this.delayMs,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final duration = motion.enabled
        ? motion.defaultDuration + Duration(milliseconds: delayMs)
        : Duration.zero;
    final style = context.m3eText.labelLargeEmphasized.copyWith(
      color: colors.onSecondaryContainer,
    );
    return AnimatedSlide(
      offset: visible ? Offset.zero : const Offset(0, 0.35),
      duration: duration,
      curve: motion.defaultSpatialCurve,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: duration,
        curve: motion.defaultEffectsCurve,
        child: IgnorePointer(
          ignoring: !visible,
          child: Material(
            color: motion.eInk ? colors.surface : colors.secondaryContainer,
            shape: StadiumBorder(
              side: motion.eInk
                  ? BorderSide(color: colors.outline, width: 1.5)
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: M3EInkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(M3ERadius.full),
              stateLayerColor: colors.onSecondaryContainer,
              child: SizedBox(
                height: 48,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        item.icon,
                        size: 18,
                        color: colors.onSecondaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Text(item.label, style: style),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _M3EFabMenuState extends State<M3EFabMenu> {
  late bool _open;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final items = widget.items;
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          ignoring: !_open,
          child: AnimatedOpacity(
            opacity: _open ? 1 : 0,
            duration: motion.defaultDuration,
            curve: motion.defaultEffectsCurve,
            child: M3EGestureRegion(
              onTap: () => _setOpen(false),
              child: const Material(
                color: Color(0x57000000),
                child: SizedBox.expand(),
              ),
            ),
          ),
        ),
        Positioned(
          right: 16,
          bottom: 18,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = items.length - 1; i >= 0; i--) ...[
                _FabMenuItemButton(
                  item: items[i],
                  visible: _open,
                  delayMs: (_open ? (items.length - 1 - i) : 0) * 45,
                  onTap: () {
                    _setOpen(false);
                    items[i].onTap?.call();
                  },
                ),
                const SizedBox(height: 10),
              ],
              Semantics(
                button: true,
                expanded: _open,
                label: widget.label,
                child: AnimatedContainer(
                  duration: motion.defaultDuration,
                  curve: motion.defaultSpatialCurve,
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: _open
                        ? colors.primary
                        : (motion.eInk
                              ? colors.surface
                              : colors.primaryContainer),
                    borderRadius: BorderRadius.circular(
                      _open ? 9999 : (motion.eInk ? 16 : 16),
                    ),
                    border: motion.eInk
                        ? Border.all(color: colors.outline, width: 1.5)
                        : null,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: M3EInkWell(
                    onTap: () => _setOpen(!_open),
                    borderRadius: BorderRadius.circular(M3ERadius.full),
                    stateLayerColor: _open
                        ? colors.onPrimary
                        : (motion.eInk
                              ? colors.onSurface
                              : colors.onPrimaryContainer),
                    child: AnimatedRotation(
                      turns: _open ? 0.125 : 0,
                      duration: motion.defaultDuration,
                      curve: motion.defaultSpatialCurve,
                      child: Icon(
                        widget.icon,
                        size: 28,
                        color: _open
                            ? colors.onPrimary
                            : (motion.eInk
                                  ? colors.onSurface
                                  : colors.onPrimaryContainer),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  void didUpdateWidget(covariant M3EFabMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.open != widget.open) _open = widget.open;
  }

  @override
  void initState() {
    super.initState();
    _open = widget.open;
  }

  void _setOpen(bool value) {
    if (_open == value) return;
    setState(() => _open = value);
    widget.onOpenChanged?.call(value);
  }
}
