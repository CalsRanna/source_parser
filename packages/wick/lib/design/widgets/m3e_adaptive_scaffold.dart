import 'package:flutter/material.dart';
import 'package:motor/motor.dart';

import '../foundation/m3e_breakpoints.dart';
import '../foundation/m3e_context_ext.dart';

/// 响应式导航外壳（DESIGN.md §5.2 / §7.1）：
/// Compact 底部 NavigationBar（带标签）；Medium/Expanded 左侧 NavigationRail。
class M3EAdaptiveScaffold extends StatelessWidget {
  final List<M3EDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;
  final Widget? floatingActionButton;

  const M3EAdaptiveScaffold({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.body,
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final size = M3EBreakpoints.of(width);
    if (size == M3EWindowSize.compact) {
      return Scaffold(
        body: body,
        floatingActionButton: floatingActionButton,
        bottomNavigationBar: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: onDestinationSelected,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            for (var i = 0; i < destinations.length; i++)
              NavigationDestination(
                icon: _NavIcon(
                  icon: destinations[i].icon,
                  selected: i == selectedIndex,
                ),
                selectedIcon: _NavIcon(
                  icon: destinations[i].selectedIcon,
                  selected: i == selectedIndex,
                ),
                label: destinations[i].label,
              ),
          ],
        ),
      );
    }
    final extended = size == M3EWindowSize.expanded;
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: selectedIndex,
            onDestinationSelected: onDestinationSelected,
            extended: extended,
            minExtendedWidth: 200,
            labelType: extended
                ? NavigationRailLabelType.none
                : NavigationRailLabelType.selected,
            backgroundColor: context.colorScheme.surfaceContainerLowest,
            destinations: [
              for (var i = 0; i < destinations.length; i++)
                NavigationRailDestination(
                  icon: _NavIcon(
                    icon: destinations[i].icon,
                    selected: i == selectedIndex,
                  ),
                  selectedIcon: _NavIcon(
                    icon: destinations[i].selectedIcon,
                    selected: i == selectedIndex,
                  ),
                  label: Text(destinations[i].label),
                ),
            ],
          ),
          Expanded(child: body),
        ],
      ),
      floatingActionButton: floatingActionButton,
    );
  }
}

/// 顶层导航图标：选中态沿 fastSpatial 弹簧微放大 1.0 → 1.08（DESIGN.md §7.1）。
class _NavIcon extends StatelessWidget {
  final IconData icon;
  final bool selected;

  const _NavIcon({required this.icon, required this.selected});

  @override
  Widget build(BuildContext context) {
    final motion = context.m3eMotion;
    return SingleMotionBuilder(
      motion: motion.fastSpatial,
      value: selected ? 1.0 : 0.0,
      active: motion.enabled,
      builder: (context, t, child) {
        final scale = 1 + 0.08 * t.clamp(0.0, 1.15);
        return Transform.scale(scale: scale, child: child);
      },
      child: Icon(icon, size: 24),
    );
  }
}

class M3EDestination {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const M3EDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}
