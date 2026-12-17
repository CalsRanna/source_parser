import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';

class SourceImportAlertDialog extends StatelessWidget {
  final String message;
  final void Function(bool)? onConfirm;

  const SourceImportAlertDialog({
    super.key,
    required this.message,
    this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return AlertDialog(
      icon: Icon(
        HugeIcons.strokeRoundedAlertCircle,
        size: 28,
        color: colors.primary,
      ),
      title: Text(
        '发现重复书源',
        style: context.m3eText.headlineSmallEmphasized.copyWith(
          color: colors.onSurface,
        ),
      ),
      content: Text(
        message,
        style: context.textTheme.bodyMedium?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => onConfirm?.call(false),
          child: const Text('保持原有'),
        ),
        FilledButton(
          onPressed: () => onConfirm?.call(true),
          child: const Text('直接覆盖'),
        ),
      ],
    );
  }
}
