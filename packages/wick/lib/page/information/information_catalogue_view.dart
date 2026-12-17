import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/chapter_entity.dart';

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
    final colors = context.colorScheme;
    final Widget trailing;
    if (loading && chapters.isEmpty) {
      trailing = const M3ELoadingIndicator(size: 24);
    } else {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '共 ${chapters.length} 章',
            style: context.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            HugeIcons.strokeRoundedArrowRight01,
            size: 18,
            color: colors.onSurfaceVariant,
          ),
        ],
      );
    }
    return M3ESegmentedListTile(
      leading: const M3ESegmentedLead(icon: HugeIcons.strokeRoundedBookOpen01),
      titleText: '目录',
      subtitleText: '查看章节列表并选择起始章节',
      trailing: trailing,
      onTap: onTap,
    );
  }
}
