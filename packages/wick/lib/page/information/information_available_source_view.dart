import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/model/available_source_entity.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/design/design.dart';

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
    var theme = Theme.of(context);
    final boldTextStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
    );
    var name = '';
    if (source.name.isNotEmpty) {
      name = '${source.name} · ';
    }
    var colorScheme = theme.colorScheme;
    var text = Text(
      '$name可用${availableSources.length}个',
      textAlign: TextAlign.right,
    );
    var children = [
      Text('书源', style: boldTextStyle),
      Expanded(child: text),
      const Icon(HugeIcons.strokeRoundedArrowRight01),
    ];
    var column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Row(children: children)],
    );
    var card = Card(
      color: colorScheme.surfaceContainerLow,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: const RoundedRectangleBorder(),
      child: Padding(padding: const EdgeInsets.all(16.0), child: column),
    );
    return M3EInkWell(onTap: onTap, child: card);
  }
}
