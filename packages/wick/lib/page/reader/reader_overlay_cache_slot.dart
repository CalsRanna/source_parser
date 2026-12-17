import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/page/reader/reader_cache_sheet_view.dart';

class ReaderOverlayCacheSlot extends StatelessWidget {
  final void Function(int)? onTap;

  const ReaderOverlayCacheSlot({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      tooltip: '缓存',
      onPressed: () => _showCacheSheet(context),
      icon: const Icon(HugeIcons.strokeRoundedDownload04, size: 20),
    );
  }

  void _showCacheSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) => ReaderCacheSheet(onCached: onTap),
    );
  }
}
