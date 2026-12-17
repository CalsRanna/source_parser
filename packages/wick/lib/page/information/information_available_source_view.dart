import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/available_source_entity.dart';
import 'package:wick/model/source_entity.dart';

class InformationAvailableSourceView extends StatelessWidget {
  final List<AvailableSourceEntity> availableSources;
  final SourceEntity source;
  final void Function()? onTap;

  const InformationAvailableSourceView({
    super.key,
    required this.availableSources,
    required this.source,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final name = source.name.isEmpty ? '未知书源' : source.name;
    return M3ESegmentedListTile(
      leading: const M3ESegmentedLead(
        icon: HugeIcons.strokeRoundedSourceCodeCircle,
      ),
      titleText: '书源',
      subtitleText: '$name · 可用 ${availableSources.length} 个',
      trailing: Icon(
        HugeIcons.strokeRoundedArrowRight01,
        size: 18,
        color: colors.onSurfaceVariant,
      ),
      onTap: onTap,
    );
  }
}
