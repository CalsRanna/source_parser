import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/router/router.gr.dart';

class SearchButton extends StatelessWidget {
  const SearchButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      tooltip: '搜索',
      onPressed: () => handleTap(context),
      icon: const Icon(HugeIcons.strokeRoundedSearch01, size: 20),
    );
  }

  void handleTap(BuildContext context) {
    SearchRoute().push(context);
  }
}
