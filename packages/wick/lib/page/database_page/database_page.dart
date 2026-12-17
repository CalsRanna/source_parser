import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/database_page/database_view_model.dart';

@RoutePage()
class DatabasePage extends StatefulWidget {
  const DatabasePage({super.key});

  @override
  State<DatabasePage> createState() => _DatabasePageState();
}

class _DatabasePageState extends State<DatabasePage> {
  final viewModel = GetIt.instance.get<DatabaseViewModel>();

  @override
  Widget build(BuildContext context) {
    return Watch((_) {
      final level = viewModel.level.value;
      return Scaffold(
        appBar: AppBar(
          scrolledUnderElevation: 0,
          title: Text(switch (level) {
            1 => '数据库预览',
            2 => viewModel.currentTable.value,
            3 => '记录详情',
            _ => '字段内容',
          }),
          actions: [
            if (level > 1)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: IconButton.filledTonal(
                  tooltip: '返回上一级',
                  onPressed: viewModel.back,
                  icon: const Icon(HugeIcons.strokeRoundedArrowUp03, size: 20),
                ),
              ),
          ],
        ),
        body: M3EResponsiveContent(
          child: switch (level) {
            1 => _buildDatabaseView(),
            2 => _buildTableView(),
            3 => _buildRowView(),
            4 => _buildColumnView(),
            _ => const SizedBox(),
          },
        ),
      );
    });
  }

  @override
  void initState() {
    super.initState();
    viewModel.initSignals();
  }

  Widget _buildColumnView() {
    final paragraphs = viewModel.columnData.value.split('\n');
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemBuilder: (context, index) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: SelectableText(
          paragraphs[index],
          style: context.textTheme.bodySmall?.copyWith(
            fontFamily: 'monospace',
            color: context.colorScheme.onSurface,
          ),
        ),
      ),
      itemCount: paragraphs.length,
    );
  }

  Widget _buildDatabaseView() {
    final tables = viewModel.tables.value;
    if (tables.isEmpty) {
      return const M3EEmptyState(
        title: '暂无数据表',
        subtitle: '数据库尚未初始化或没有可预览的表。',
        icon: HugeIcons.strokeRoundedDatabase,
      );
    }
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      children: [
        M3ESegmentedListSection(
          children: [
            for (var i = 0; i < tables.length; i++)
              M3ESegmentedListTile(
                leading: const M3ESegmentedLead(
                  icon: HugeIcons.strokeRoundedDatabase,
                ),
                titleText: tables[i],
                trailing: Icon(
                  HugeIcons.strokeRoundedArrowRight01,
                  size: 18,
                  color: context.colorScheme.onSurfaceVariant,
                ),
                onTap: () => viewModel.getTableData(i),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildRowView() {
    final keys = viewModel.rowData.value.keys.toList();
    final values = viewModel.rowData.value.values.toList();
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      children: [
        M3ESegmentedListSection(
          children: [
            for (var i = 0; i < keys.length; i++)
              M3ESegmentedListTile(
                titleText: keys[i].toString(),
                subtitleText: values[i].toString(),
                trailing: Icon(
                  HugeIcons.strokeRoundedArrowRight01,
                  size: 18,
                  color: context.colorScheme.onSurfaceVariant,
                ),
                onTap: () => viewModel.getColumnData(i),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildTableView() {
    final rows = viewModel.tableData.value;
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      children: [
        M3ESegmentedListSection(
          children: [
            for (var i = 0; i < rows.length; i++)
              M3ESegmentedListTile(
                titleText: rows[i].toString(),
                trailing: Icon(
                  HugeIcons.strokeRoundedArrowRight01,
                  size: 18,
                  color: context.colorScheme.onSurfaceVariant,
                ),
                onTap: () => viewModel.getRowData(i),
              ),
          ],
        ),
      ],
    );
  }
}
