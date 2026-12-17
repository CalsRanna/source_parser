import 'package:flutter/material.dart';
import 'package:wick/design/design.dart';

class RuleGroupLabel extends StatelessWidget {
  final String label;

  const RuleGroupLabel(this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        label,
        style: context.m3eText.labelLargeEmphasized.copyWith(
          color: context.colorScheme.primary,
        ),
      ),
    );
  }
}
