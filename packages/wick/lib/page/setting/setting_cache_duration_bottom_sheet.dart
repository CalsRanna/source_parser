import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';

class SettingCacheDurationBottomSheet extends StatelessWidget {
  final int selected;
  const SettingCacheDurationBottomSheet({super.key, this.selected = 8});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: M3ESegmentedListSection(
          label: '缓存时长',
          children: [
            for (var index = 0; index < 4; index++)
              () {
                final hour = index * 8;
                return M3ESegmentedListTile(
                  titleText: _getText(hour),
                  selected: selected == hour,
                  trailing: selected == hour
                      ? const Icon(HugeIcons.strokeRoundedTick02, size: 20)
                      : null,
                  onTap: () => Navigator.of(context).pop(hour),
                );
              }(),
          ],
        ),
      ),
    );
  }

  String _getText(int hour) {
    return switch (hour) {
      0 => '不缓存',
      24 => '1天',
      _ => '$hour小时',
    };
  }
}
