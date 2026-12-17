import 'package:flutter/material.dart';
import 'package:wick/design/design.dart';

class SourceImportLoadingDialog extends StatelessWidget {
  const SourceImportLoadingDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const M3ELoadingIndicator(size: 48),
            const SizedBox(height: 16),
            Text(
              '正在解析书源…',
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 12),
            const SizedBox(
              width: 160,
              height: 8,
              child: M3EWavyProgressIndicator(height: 8),
            ),
          ],
        ),
      ),
    );
  }
}
