import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/component/reader/reader_turning_mode.dart';
import 'package:wick/design/design.dart';

class SettingTurningModeBottomSheet extends StatelessWidget {
  final PageTurnMode mode;
  final Function(PageTurnMode) onSelected;
  const SettingTurningModeBottomSheet({
    super.key,
    required this.mode,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    const entries = [
      (
        PageTurnMode.slide,
        '滑动翻页',
        '跟随手指滑动',
        HugeIcons.strokeRoundedArrowLeftRight,
      ),
      (PageTurnMode.cover, '覆盖翻页', '新页覆盖旧页', HugeIcons.strokeRoundedLayers01),
      (PageTurnMode.curl, '仿真翻页', '拟真书页翻动', HugeIcons.strokeRoundedBookOpen02),
      (PageTurnMode.none, '无动画', '即时切换章节', HugeIcons.strokeRoundedFlash),
    ];
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: M3ESegmentedListSection(
          label: '翻页方式',
          children: [
            for (final entry in entries)
              M3ESegmentedListTile(
                leading: M3ESegmentedLead(
                  icon: entry.$4,
                  selected: mode == entry.$1,
                ),
                titleText: entry.$2,
                subtitleText: entry.$3,
                selected: mode == entry.$1,
                trailing: mode == entry.$1
                    ? const Icon(HugeIcons.strokeRoundedTick02, size: 20)
                    : null,
                onTap: () => onSelected(entry.$1),
              ),
          ],
        ),
      ),
    );
  }
}
