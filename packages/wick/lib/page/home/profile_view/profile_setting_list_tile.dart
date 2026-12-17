import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';

class ProfileSettingListTile extends StatelessWidget {
  final IconData? icon;
  final void Function()? onTap;
  final String title;

  const ProfileSettingListTile({
    super.key,
    this.icon,
    this.onTap,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return M3ESegmentedListTile(
      leading: icon == null ? null : M3ESegmentedLead(icon: icon!),
      titleText: title,
      trailing: Icon(
        HugeIcons.strokeRoundedArrowRight01,
        size: 18,
        color: context.colorScheme.onSurfaceVariant,
      ),
      onTap: onTap,
    );
  }
}
