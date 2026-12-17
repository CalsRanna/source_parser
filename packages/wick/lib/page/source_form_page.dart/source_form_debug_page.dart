import 'dart:convert';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/page/source_form_page.dart/source_form_debug_view_model.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/util/string_extension.dart';

@RoutePage()
class SourceFormDebugPage extends StatefulWidget {
  final SourceEntity source;
  const SourceFormDebugPage({super.key, required this.source});

  @override
  State<StatefulWidget> createState() => _SourceFormDebugPageState();
}

class _SourceFormDebugPageState extends State<SourceFormDebugPage> {
  final viewModel = GetIt.instance.get<SourceFormDebugViewModel>();

  @override
  void initState() {
    super.initState();
    viewModel.source.value = widget.source;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton.filledTonal(
              tooltip: '调试',
              icon: const Icon(
                HugeIcons.strokeRoundedCursorMagicSelection02,
                size: 20,
              ),
              onPressed: viewModel.debug,
            ),
          ),
        ],
        title: const Text('书源调试'),
      ),
      body: StreamBuilder(
        stream: viewModel.debug(),
        builder: (context, snapshot) {
          final waiting = snapshot.connectionState != ConnectionState.done;
          Widget? tile;
          if (snapshot.hasData && snapshot.data != null) {
            final entity = snapshot.data!;
            final jsonList = jsonDecode(entity.json);
            final dynamic jsonMap = jsonList is List && jsonList.isNotEmpty
                ? jsonList[0]
                : jsonList;
            if (jsonMap is Map) {
              tile = _Tile(
                response: jsonMap.toString(),
                result: jsonMap,
                title: entity.title,
              );
            }
          }
          return M3EResponsiveContent(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                context.m3eHorizontalPadding,
                8,
                context.m3eHorizontalPadding,
                24,
              ),
              children: [
                if (waiting)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: M3EWavyProgressIndicator(height: 6),
                  ),
                if (tile != null)
                  tile
                else if (!waiting)
                  const M3EEmptyState(
                    title: '暂无调试结果',
                    subtitle: '点击右上角按钮开始调试该书源。',
                    icon: HugeIcons.strokeRoundedCursorMagicSelection02,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final String? response;
  final dynamic result;
  final String title;

  const _Tile({this.response, this.result, required this.title});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final rawText = response.plain() ?? '解析失败';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        M3ESectionLabel(
          title,
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        ),
        M3ESegmentedListSection(
          padding: EdgeInsets.zero,
          children: [
            M3ESegmentedListTile(
              leading: const M3ESegmentedLead(
                icon: HugeIcons.strokeRoundedSourceCodeCircle,
              ),
              titleText: '网页数据',
              subtitleText: rawText,
              trailing: Icon(
                HugeIcons.strokeRoundedArrowRight01,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
              onTap: () => showRawData(context),
            ),
            if (result != null)
              M3ESegmentedListTile(
                leading: const M3ESegmentedLead(
                  icon: HugeIcons.strokeRoundedBookOpen01,
                ),
                titleText: '解析数据',
                subtitleText: result.toString(),
                trailing: Icon(
                  HugeIcons.strokeRoundedArrowRight01,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
                onTap: () => showJsonData(context),
              ),
          ],
        ),
      ],
    );
  }

  void showJsonData(BuildContext context) {
    if (result == null) return;
    JsonDataRoute(data: jsonEncode(result)).push(context);
  }

  void showRawData(BuildContext context) {
    if (response == null) return;
    RawDataRoute(data: response!).push(context);
  }
}
