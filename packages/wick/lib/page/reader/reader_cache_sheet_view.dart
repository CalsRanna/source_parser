import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';

class ReaderCacheSheet extends StatelessWidget {
  final void Function(int)? onCached;
  const ReaderCacheSheet({super.key, this.onCached});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(
                '缓存章节',
                style: context.m3eText.titleLargeEmphasized.copyWith(
                  color: context.colorScheme.onSurface,
                ),
              ),
            ),
            M3ESegmentedListSection(
              padding: EdgeInsets.zero,
              children: [
                _option(context, 50, '缓存 50 章', '从下一章开始缓存 50 章'),
                _option(context, 100, '缓存 100 章', '从下一章开始缓存 100 章'),
                _option(context, 200, '缓存 200 章', '从下一章开始缓存 200 章'),
                _option(context, 0, '缓存全部', '缓存当前章节之后的全部章节'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void handleTap(BuildContext context, int count) {
    onCached?.call(count);
    Navigator.of(context).pop();
  }

  Widget _option(
    BuildContext context,
    int count,
    String title,
    String subtitle,
  ) {
    return M3ESegmentedListTile(
      leading: const M3ESegmentedLead(
        icon: HugeIcons.strokeRoundedInboxDownload,
      ),
      titleText: title,
      subtitleText: subtitle,
      trailing: Icon(
        HugeIcons.strokeRoundedArrowRight01,
        size: 18,
        color: context.colorScheme.onSurfaceVariant,
      ),
      onTap: () => handleTap(context, count),
    );
  }
}
