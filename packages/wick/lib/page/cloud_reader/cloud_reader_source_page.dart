import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/cloud_search_book_entity.dart';
import 'package:wick/page/cloud_reader/cloud_reader_source_view_model.dart';
import 'package:wick/util/dialog_util.dart';

@RoutePage()
class CloudReaderSourcePage extends StatefulWidget {
  final String bookUrl;
  final String currentOrigin;

  const CloudReaderSourcePage({
    super.key,
    required this.bookUrl,
    required this.currentOrigin,
  });

  @override
  State<CloudReaderSourcePage> createState() => _CloudReaderSourcePageState();
}

class _CloudReaderSourcePageState extends State<CloudReaderSourcePage> {
  final viewModel = GetIt.instance.get<CloudReaderSourceViewModel>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: const Text('换源'),
        actions: [
          Watch((_) {
            final searching =
                viewModel.isSearching.value &&
                viewModel.sources.value.isNotEmpty;
            if (searching || viewModel.isLoadingMore.value) {
              return const Padding(
                padding: EdgeInsets.all(12),
                child: M3ELoadingIndicator(size: 24),
              );
            }
            if (!viewModel.hasMore.value) return const SizedBox.shrink();
            return IconButton(
              tooltip: '加载更多',
              icon: const Icon(HugeIcons.strokeRoundedArrowDown01),
              onPressed: () => viewModel.loadMore(widget.bookUrl),
            );
          }),
        ],
      ),
      body: Watch((_) {
        final sources = viewModel.sources.value;
        if (viewModel.isSearching.value && sources.isEmpty) {
          return const Center(child: M3ELoadingIndicator(size: 40));
        }
        if (sources.isEmpty) {
          return const M3EEmptyState(
            title: '没有找到可用的书源',
            subtitle: '稍后重试，或检查网络与云端服务器设置。',
            icon: HugeIcons.strokeRoundedExchange01,
          );
        }
        return M3EResponsiveContent(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
            children: [
              M3ESegmentedListSection(
                children: [
                  for (var i = 0; i < sources.length; i++)
                    _buildSourceTile(context, sources[i]),
                ],
              ),
            ],
          ),
        );
      }),
    );
  }

  @override
  void initState() {
    super.initState();
    viewModel.searchSources(widget.bookUrl);
  }

  Widget _buildSourceTile(BuildContext context, CloudSearchBookEntity source) {
    final isActive = source.origin == widget.currentOrigin;
    return M3ESegmentedListTile(
      leading: M3ESegmentedLead(
        icon: HugeIcons.strokeRoundedSourceCodeCircle,
        selected: isActive,
      ),
      titleText: source.originName,
      subtitleText: source.latestChapterTitle,
      selected: isActive,
      trailing: isActive
          ? Icon(
              HugeIcons.strokeRoundedTick02,
              size: 20,
              color: context.colorScheme.primary,
            )
          : null,
      onTap: () => _switchSource(source),
    );
  }

  Future<void> _switchSource(CloudSearchBookEntity source) async {
    DialogUtil.loading();
    final success = await viewModel.switchSource(widget.bookUrl, source);
    DialogUtil.dismiss();
    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop(source.bookUrl);
    } else {
      DialogUtil.snackBar('换源失败');
    }
  }
}
