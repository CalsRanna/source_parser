import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';

/// “我的”页分组设置项：继承自 [M3ESegmentedListTile]，
/// 以便 `M3ESegmentedListSection` 正确计算首/中/末项圆角。
class ProfileSettingListTile extends M3ESegmentedListTile {
  ProfileSettingListTile({
    super.key,
    required IconData icon,
    required String title,
    String? subtitle,
    super.onTap,
  }) : super(
         leading: M3ESegmentedLead(icon: icon),
         titleText: title,
         subtitleText: subtitle,
         trailing: const Icon(HugeIcons.strokeRoundedArrowRight01, size: 16),
       );
}
