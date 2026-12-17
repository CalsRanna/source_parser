import 'package:flutter/material.dart';

import '../foundation/m3e_breakpoints.dart';
import '../foundation/m3e_context_ext.dart';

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
            for (final destination in destinations)
              NavigationDestination(
                icon: Icon(destination.icon, size: 24),
                selectedIcon: Icon(destination.selectedIcon, size: 24),
                label: destination.label,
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
              for (final destination in destinations)
                NavigationRailDestination(
                  icon: Icon(destination.icon, size: 24),
                  selectedIcon: Icon(destination.selectedIcon, size: 24),
                  label: Text(destination.label),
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
