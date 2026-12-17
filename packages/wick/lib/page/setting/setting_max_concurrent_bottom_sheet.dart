import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';

class SettingMaxConcurrentBottomSheet extends StatelessWidget {
  final int selected;
  const SettingMaxConcurrentBottomSheet({super.key, this.selected = 16});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: M3ESegmentedListSection(
          label: '最大线程数量',
          children: [
            for (var index = 0; index < 8; index++)
              () {
                final concurrent = (index + 1) * 4;
                return M3ESegmentedListTile(
                  titleText: '$concurrent线程',
                  selected: selected == concurrent,
                  trailing: selected == concurrent
                      ? const Icon(HugeIcons.strokeRoundedTick02, size: 20)
                      : null,
                  onTap: () => Navigator.of(context).pop(concurrent),
                );
              }(),
          ],
        ),
      ),
    );
  }
}
