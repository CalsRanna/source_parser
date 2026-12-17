import 'package:flutter/material.dart';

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
    // ignore: wick_design_lint/design_no_surface_tint
    var surfaceTint = colorScheme.surfaceTint;
    // ignore: wick_design_lint/design_no_raw_text_style
    const boldTextStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
    var switchWidget = Switch(
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      value: isArchive,
      onChanged: (value) {},
    );
    var children = [
      const Text('归档', style: boldTextStyle),
      const Spacer(),
      switchWidget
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
      // ignore: wick_design_lint/design_no_alpha_color
      color: surfaceTint.withValues(alpha: 0.05),
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: const RoundedRectangleBorder(),
      child: padding,
    );
    // ignore: wick_design_lint/design_no_raw_gesture_detector
    return GestureDetector(onTap: onTap, child: card);
  }
}
