import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';

class InformationArchiveView extends StatelessWidget {
  final bool isArchive;
  final void Function()? onTap;

  const InformationArchiveView({
    super.key,
    required this.isArchive,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return M3ESegmentedListTile(
      leading: const M3ESegmentedLead(icon: HugeIcons.strokeRoundedArchive),
      titleText: '归档',
      subtitleText: '归档后从书架主列表收起',
      trailing: Switch(
        value: isArchive,
        onChanged: onTap == null ? null : (_) => onTap!.call(),
      ),
      onTap: onTap,
    );
  }
}
