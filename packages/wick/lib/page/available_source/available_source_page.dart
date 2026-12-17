import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/available_source_entity.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/page/available_source/available_source_view_model.dart';
import 'package:wick/util/dialog_util.dart';

@RoutePage()
class AvailableSourcePage extends StatefulWidget {
  final List<AvailableSourceEntity>? availableSources;
  final BookEntity book;

  const AvailableSourcePage({
    super.key,
    this.availableSources,
    required this.book,
  });

  @override
  State<AvailableSourcePage> createState() => _AvailableSourcePageState();
}

class _AvailableSourcePageState extends State<AvailableSourcePage> {
  final viewModel = GetIt.instance.get<AvailableSourceViewModel>();

  @override
  void initState() {
    super.initState();
    viewModel.initSignals(
      availableSources: widget.availableSources ?? [],
      book: widget.book,
    );
  }

  void switchSource(BuildContext context, int index) async {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: []);
    viewModel.updateAvailableSource(context, index);
  }

  Future<void> _refresh() async {
    try {
      await viewModel.refreshAvailableSources();
    } catch (_) {
      if (!mounted) return;
      DialogUtil.snackBar('刷新可用书源失败');
    }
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
              tooltip: '新增',
              onPressed: () =>
                  viewModel.navigateAvailableSourceFormPage(context),
              icon: const Icon(HugeIcons.strokeRoundedAdd01, size: 20),
            ),
          ),
        ],
        title: const Text(StringConfig.availableSource),
      ),
      body: Watch((_) {
        final sources = viewModel.availableSources.value;
        return M3EResponsiveContent(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                if (sources.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: M3EEmptyState(
                      title: '暂无可用书源',
                      subtitle: '下拉刷新自动搜索，或点击右上角手动添加书源地址。',
                      icon: HugeIcons.strokeRoundedSourceCodeCircle,
                      action: M3EExpressiveButton(
                        label: '手动添加',
                        icon: HugeIcons.strokeRoundedAdd01,
                        onPressed: () =>
                            viewModel.navigateAvailableSourceFormPage(context),
                      ),
                    ),
                  )
                else
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: M3ESegmentedListSection(
                        children: [
                          for (var i = 0; i < sources.length; i++)
                            _buildTile(context, sources[i], i),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildTile(
    BuildContext context,
    AvailableSourceEntity availableSource,
    int index,
  ) {
    final active = viewModel.checkIsActive(index);
    final name = availableSource.name.isEmpty
        ? '未知书源'
        : availableSource.name;
    final latestChapter = availableSource.latestChapter.isEmpty
        ? '未知最新章节'
        : availableSource.latestChapter;
    return M3ESegmentedListTile(
      leading: M3ESegmentedLead(
        icon: HugeIcons.strokeRoundedSourceCodeCircle,
        selected: active,
      ),
      titleText: name,
      subtitleText: latestChapter,
      selected: active,
      trailing: active
          ? Icon(
              HugeIcons.strokeRoundedTick02,
              size: 20,
              color: context.colorScheme.primary,
            )
          : null,
      onTap: () => switchSource(context, index),
      onLongPress: () => viewModel.openBottomSheet(index),
    );
  }
}
