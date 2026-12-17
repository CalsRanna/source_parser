import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

class SettingClearCacheDialog extends StatelessWidget {
  const SettingClearCacheDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      icon: Icon(
        HugeIcons.strokeRoundedClean,
        size: 28,
        color: colors.error,
      ),
      title: const Text('清空缓存'),
      content: const Text('确定清空所有已缓存的内容？'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: colors.error,
            foregroundColor: colors.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('清空'),
        ),
      ],
    );
  }
}
