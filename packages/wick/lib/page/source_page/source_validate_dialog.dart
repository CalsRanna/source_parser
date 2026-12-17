import 'package:flutter/material.dart';
import 'package:wick/design/design.dart';

class SourceValidateDialog extends StatelessWidget {
  final double? progress;
  const SourceValidateDialog({super.key, this.progress});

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
              '校验书源需要的时间比较长，请耐心等待',
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 160,
              height: 8,
              child: M3EWavyProgressIndicator(value: progress, height: 8),
            ),
          ],
        ),
      ),
    );
  }
}
