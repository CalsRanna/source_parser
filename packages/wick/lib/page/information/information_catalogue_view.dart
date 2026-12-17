import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/chapter_entity.dart';
import 'package:wick/widget/loading.dart';
import 'package:wick/design/design.dart';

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
    var padding = Padding(
      padding: const EdgeInsets.all(16.0),
      child: _buildRow(context),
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

  Row _buildRow(BuildContext context) {
    final boldTextStyle = Theme.of(
      context,
    ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600);
    var indicator = SizedBox(
      height: 24,
      width: 24,
      child: const LoadingIndicator(),
    );
    var text = Text('共${chapters.length}章', textAlign: TextAlign.right);
    var icon = Icon(HugeIcons.strokeRoundedArrowRight01);
    var children = [
      Text('目录', style: boldTextStyle),
      const Spacer(),
      if (loading && chapters.isEmpty) indicator,
      if (!loading || chapters.isNotEmpty) ...[text, icon],
    ];
    return Row(children: children);
  }
}
