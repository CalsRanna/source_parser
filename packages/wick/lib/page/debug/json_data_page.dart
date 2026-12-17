import 'dart:convert';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';
import 'package:wick/router/router.gr.dart';

@RoutePage()
class JsonDataPage extends StatelessWidget {
  final String data;
  final String? title;
  const JsonDataPage({super.key, required this.data, this.title});

  @override
  Widget build(BuildContext context) {
    final decoded = _tryDecode();
    if (decoded == null) return _buildText(context);
    if (decoded is List) return _buildList(context, decoded);
    if (decoded is Map) return _buildMap(context, decoded);
    return _buildText(context);
  }

  dynamic _tryDecode() {
    try {
      return jsonDecode(data);
    } catch (_) {
      return null;
    }
  }

  void _open(BuildContext context, String data, String title) {
    if (data.isEmpty) return;
    JsonDataRoute(data: data, title: title).push(context);
  }

  Widget _buildList(BuildContext context, List<dynamic> list) {
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: Text(title ?? '解析数据'),
      ),
      body: M3EResponsiveContent(
        child: ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 24),
          children: [
            if (list.isEmpty)
              const M3EEmptyState(
                title: '列表为空',
                subtitle: '当前节点没有可展示的子项。',
                icon: HugeIcons.strokeRoundedSourceCodeCircle,
              )
            else
              M3ESegmentedListSection(
                children: [
                  for (var i = 0; i < list.length; i++)
                    M3ESegmentedListTile(
                      leading: const M3ESegmentedLead(
                        icon: HugeIcons.strokeRoundedSourceCodeCircle,
                      ),
                      titleText: '${i + 1}',
                      subtitleText: list[i].toString(),
                      trailing: Icon(
                        HugeIcons.strokeRoundedArrowRight01,
                        size: 18,
                        color: context.colorScheme.onSurfaceVariant,
                      ),
                      onTap: () =>
                          _open(context, jsonEncode(list[i]), '${i + 1}'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMap(BuildContext context, Map<dynamic, dynamic> map) {
    final entries = map.entries.toList();
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: Text(title ?? '解析数据'),
      ),
      body: M3EResponsiveContent(
        child: ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 24),
          children: [
            if (entries.isEmpty)
              const M3EEmptyState(
                title: '对象为空',
                subtitle: '当前节点没有可展示的字段。',
                icon: HugeIcons.strokeRoundedSourceCodeCircle,
              )
            else
              M3ESegmentedListSection(
                children: [
                  for (final entry in entries)
                    M3ESegmentedListTile(
                      titleText: entry.key.toString(),
                      subtitleText: entry.value.plain() ?? entry.value.toString(),
                      trailing: Icon(
                        HugeIcons.strokeRoundedArrowRight01,
                        size: 18,
                        color: context.colorScheme.onSurfaceVariant,
                      ),
                      onTap: () => _open(
                        context,
                        entry.value.toString(),
                        entry.key.toString(),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildText(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: Text(title ?? '解析数据'),
      ),
      body: M3EResponsiveContent(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            context.m3eHorizontalPadding,
            8,
            context.m3eHorizontalPadding,
            24,
          ),
          child: SelectableText(
            data,
            style: context.textTheme.bodySmall?.copyWith(
              fontFamily: 'monospace',
              color: context.colorScheme.onSurface,
              height: 1.5,
            ),
          ),
        ),
      ),
    );
  }
}
