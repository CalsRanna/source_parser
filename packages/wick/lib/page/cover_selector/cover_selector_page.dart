import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/page/cover_selector/cover_selector_view_model.dart';
import 'package:wick/widget/book_cover.dart';

@RoutePage()
class CoverSelectorPage extends StatefulWidget {
  final BookEntity book;
  const CoverSelectorPage({super.key, required this.book});

  @override
  State<CoverSelectorPage> createState() => _CoverSelectorPageState();
}

class _CoverSelectorPageState extends State<CoverSelectorPage> {
  final viewModel = GetIt.instance.get<CoverSelectorViewModel>();

  @override
  void initState() {
    super.initState();
    viewModel.initSignals(widget.book);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: const Text('更改封面'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton.filledTonal(
              tooltip: '刷新候选封面',
              onPressed: viewModel.refreshCovers,
              icon: const Icon(HugeIcons.strokeRoundedRefresh, size: 20),
            ),
          ),
        ],
      ),
      body: Watch((_) {
        if (viewModel.isLoading.value) {
          return const Center(child: M3ELoadingIndicator(size: 40));
        }
        final covers = viewModel.covers.value;
        if (covers.isEmpty) {
          return M3EEmptyState(
            title: '还没有候选封面',
            subtitle: '下拉刷新，或点击按钮重新从书源获取封面。',
            icon: HugeIcons.strokeRoundedImage01,
            action: M3EExpressiveButton(
              label: '获取封面',
              icon: HugeIcons.strokeRoundedRefresh,
              onPressed: viewModel.refreshCovers,
            ),
          );
        }
        return M3EResponsiveContent(
          child: RefreshIndicator(
            onRefresh: viewModel.refreshCovers,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    context.m3eHorizontalPadding,
                    8,
                    context.m3eHorizontalPadding,
                    24,
                  ),
                  sliver: SliverLayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.crossAxisExtent;
                      final columns = width >= 600
                          ? 5
                          : (width >= 420 ? 4 : 3);
                      return SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          childAspectRatio: 3 / 4,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => ClipRRect(
                            borderRadius: BorderRadius.circular(
                              M3ERadius.medium,
                            ),
                            child: BookCover(
                              url: covers[index].url,
                              width: double.infinity,
                              height: double.infinity,
                              borderRadius: 0,
                            ),
                          ),
                          childCount: covers.length,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
