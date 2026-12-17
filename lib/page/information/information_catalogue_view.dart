import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/chapter_entity.dart';
import 'package:wick/widget/loading.dart';

class InformationCatalogueView extends StatelessWidget {
  final BookEntity book;
  final List<ChapterEntity> chapters;
  final bool loading;
  final void Function()? onTap;

  const InformationCatalogueView({
    super.key,
    required this.book,
    required this.chapters,
    this.loading = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    var colorScheme = Theme.of(context).colorScheme;
    // ignore: wick_design_lint/design_no_surface_tint
    var surfaceTint = colorScheme.surfaceTint;
    var padding = Padding(
      padding: const EdgeInsets.all(16.0),
      child: _buildRow(),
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

  Row _buildRow() {
    // ignore: wick_design_lint/design_no_raw_text_style
    const boldTextStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
    var indicator = SizedBox(
      height: 24,
      width: 24,
      child: const LoadingIndicator(),
    );
    var text = Text('共${chapters.length}章', textAlign: TextAlign.right);
    var icon = Icon(HugeIcons.strokeRoundedArrowRight01);
    var children = [
      const Text('目录', style: boldTextStyle),
      const Spacer(),
      if (loading && chapters.isEmpty) indicator,
      if (!loading || chapters.isNotEmpty) ...[text, icon]
    ];
    return Row(children: children);
  }
}
