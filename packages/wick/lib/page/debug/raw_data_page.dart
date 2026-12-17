import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:wick/design/design.dart';

@RoutePage()
class RawDataPage extends StatelessWidget {
  final String data;
  const RawDataPage({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final paragraphs = data.split('\n');
    return Scaffold(
      appBar: AppBar(scrolledUnderElevation: 0, title: const Text('网页数据')),
      body: M3EResponsiveContent(
        child: ListView.builder(
          padding: EdgeInsets.fromLTRB(
            context.m3eHorizontalPadding,
            8,
            context.m3eHorizontalPadding,
            24,
          ),
          itemCount: paragraphs.length,
          itemBuilder: (context, index) => Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: SelectableText(
              paragraphs[index],
              style: context.textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                color: context.colorScheme.onSurface,
                height: 1.5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
