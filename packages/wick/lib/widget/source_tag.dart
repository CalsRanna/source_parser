import 'package:flutter/material.dart';
import 'package:wick/design/design.dart';

class SourceTag extends StatelessWidget {
  final String label;

  const SourceTag(this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    if (label.isEmpty) return const SizedBox();
    final colors = context.colorScheme;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: colors.secondaryContainer,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Text(
        label,
        style: context.m3eText.labelSmallEmphasized.copyWith(
          color: colors.onSecondaryContainer,
        ),
      ),
    );
  }
}
