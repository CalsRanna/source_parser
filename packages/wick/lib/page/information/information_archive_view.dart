import 'package:flutter/material.dart';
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
    var theme = Theme.of(context);
    var colorScheme = theme.colorScheme;
    final boldTextStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
    );
    var switchWidget = Switch(value: isArchive, onChanged: (value) {});
    var children = [
      Text('归档', style: boldTextStyle),
      const Spacer(),
      switchWidget,
    ];
    var column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Row(children: children)],
    );
    var padding = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8),
      child: column,
    );
    var card = Card(
      color: colorScheme.surfaceContainerLow,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: const RoundedRectangleBorder(),
      child: padding,
    );
    return M3EInkWell(onTap: onTap, child: card);
  }
}
