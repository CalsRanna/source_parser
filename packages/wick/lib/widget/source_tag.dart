import 'package:flutter/material.dart';

class SourceTag extends StatelessWidget {
  final String label;

  const SourceTag(this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    if (label.isEmpty) return const SizedBox();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final onPrimary = colorScheme.onPrimary;
    final boxDecoration = BoxDecoration(
      borderRadius: BorderRadius.circular(4),
      color: colorScheme.primaryContainer,
    );
    return Container(
      decoration: boxDecoration,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(color: onPrimary),
      ),
    );
  }
}
