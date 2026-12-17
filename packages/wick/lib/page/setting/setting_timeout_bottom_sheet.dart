import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';

class SettingTimeoutBottomSheet extends StatelessWidget {
  final int selected;
  const SettingTimeoutBottomSheet({super.key, this.selected = 30});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: M3ESegmentedListSection(
          label: '请求超时',
          children: [
            for (var index = 0; index < 4; index++)
              () {
                final timeout = (index + 1) * 15;
                return M3ESegmentedListTile(
                  titleText: '$timeout秒',
                  selected: selected == timeout,
                  trailing: selected == timeout
                      ? const Icon(HugeIcons.strokeRoundedTick02, size: 20)
                      : null,
                  onTap: () => Navigator.of(context).pop(timeout),
                );
              }(),
          ],
        ),
      ),
    );
  }
}
