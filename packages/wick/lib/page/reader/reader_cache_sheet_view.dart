import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';

class ReaderCacheSheet extends StatefulWidget {
  final void Function(int)? onCached;
  const ReaderCacheSheet({super.key, this.onCached});

  @override
  State<ReaderCacheSheet> createState() => _ReaderCacheSheetState();
}

class _ReaderCacheSheetState extends State<ReaderCacheSheet> {
  int selected = 50;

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
            Text(
              '从下一章开始缓存，选择缓存范围：',
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            M3EButtonGroup<int>(
              expanded: true,
              height: 48,
              selected: selected,
              onChanged: (value) => setState(() => selected = value),
              items: const [
                M3EButtonGroupItem(value: 50, label: '后 50 章'),
                M3EButtonGroupItem(value: 100, label: '后 100 章'),
                M3EButtonGroupItem(value: 0, label: '全部'),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                widget.onCached?.call(selected);
                Navigator.of(context).pop();
              },
              icon: const Icon(HugeIcons.strokeRoundedInboxDownload, size: 18),
              label: Text(selected == 0 ? '缓存全部' : '缓存后 $selected 章'),
            ),
          ],
        ),
      ),
    );
  }
}
