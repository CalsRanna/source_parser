import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/home/bookshelf_view/bookshelf_view.dart';
import 'package:wick/page/home/explore_view/explore_view.dart';
import 'package:wick/page/home/home_view_model.dart';
import 'package:wick/page/home/profile_view/profile_view.dart';

@RoutePage()
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _destinations = [
    M3EDestination(
      icon: HugeIcons.strokeRoundedBookOpen02,
      selectedIcon: HugeIcons.strokeRoundedBookOpen02,
      label: '书架',
    ),
    M3EDestination(
      icon: HugeIcons.strokeRoundedDiscoverCircle,
      selectedIcon: HugeIcons.strokeRoundedDiscoverCircle,
      label: '发现',
    ),
    M3EDestination(
      icon: HugeIcons.strokeRoundedUser,
      selectedIcon: HugeIcons.strokeRoundedUser,
      label: '我的',
    ),
  ];

  final viewModel = GetIt.instance.get<HomeViewModel>();

  @override
  Widget build(BuildContext context) {
    return Watch((_) {
      return M3EAdaptiveScaffold(
        destinations: _destinations,
        selectedIndex: viewModel.index.value,
        onDestinationSelected: _selectDestination,
        body: PageView(
          controller: viewModel.controller,
          onPageChanged: viewModel.changePage,
          physics: const NeverScrollableScrollPhysics(),
          children: const [BookshelfView(), ExploreView(), ProfileView()],
        ),
      );
    });
  }

  @override
  void dispose() {
    viewModel.dispose();
    super.dispose();
  }

  void _selectDestination(int index) {
    M3EHaptics.selection();
    viewModel.selectDestination(index);
  }
}
