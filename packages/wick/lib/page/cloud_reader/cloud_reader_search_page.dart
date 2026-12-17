import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/cloud_reader/cloud_reader_search_view_model.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/service/cloud_reader_api_client.dart';
import 'package:wick/util/dialog_util.dart';
import 'package:wick/widget/book_cover.dart';

@RoutePage()
class CloudReaderSearchPage extends StatefulWidget {
  const CloudReaderSearchPage({super.key});

  @override
  State<CloudReaderSearchPage> createState() => _CloudReaderSearchPageState();
}

class _CloudReaderSearchPageState extends State<CloudReaderSearchPage> {
  final viewModel = GetIt.instance.get<CloudReaderSearchViewModel>();
  final searchController = TextEditingController();
  final scrollController = ScrollController();

  @override
  Widget build(BuildContext context) {
    final header = Watch(
      (_) => M3ESearchHeader(
        controller: searchController,
        isSearching: viewModel.isSearching.value,
        onSearch: () => viewModel.search(searchController.text),
        onBack: () => context.router.maybePop(),
        hintText: '搜索云端书籍',
        autofocus: true,
      ),
    );
    final progress = Watch(
      (_) => viewModel.isSearching.value && viewModel.results.value.isNotEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: M3EWavyProgressIndicator(height: 4),
            )
          : const SizedBox.shrink(),
    );
    return Scaffold(
      body: SafeArea(
        child: M3EResponsiveContent(
          child: Column(
            children: [
              header,
              progress,
              Expanded(
                child: Watch((_) {
                  final results = viewModel.results.value;
                  final searching = viewModel.isSearching.value;
                  if (searching && results.isEmpty) {
                    return const Center(child: M3ELoadingIndicator(size: 40));
                  }
                  if (results.isEmpty) {
                    return const M3EEmptyState(
                      title: '搜索云书城',
                      subtitle: '输入书名、作者或关键词，从云端书源中查找作品。',
                      icon: HugeIcons.strokeRoundedSearch01,
                    );
                  }
                  return ListView.builder(
                    controller: scrollController,
                    padding: EdgeInsets.fromLTRB(
                      context.m3eHorizontalPadding,
                      8,
                      context.m3eHorizontalPadding,
                      24,
                    ),
                    itemCount: results.length + 1,
                    itemBuilder: (context, index) {
                      if (index == results.length) {
                        return searching
                            ? const Padding(
                                padding: EdgeInsets.all(16),
                                child: Center(
                                  child: M3ELoadingIndicator(size: 28),
                                ),
                              )
                            : const SizedBox(height: 8);
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _resultTile(context, index),
                      );
                    },
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    scrollController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!scrollController.hasClients) return;
    if (scrollController.position.pixels >=
        scrollController.position.maxScrollExtent - 240) {
      viewModel.loadMore();
    }
  }

  Widget _resultTile(BuildContext context, int index) {
    final colors = context.colorScheme;
    final book = viewModel.results.value[index];
    final coverUrl = CloudReaderApiClient().getCoverUrl(book.coverUrl);
    final subtitle = [
      if (book.author.isNotEmpty) book.author,
      if (book.originName.isNotEmpty) book.originName,
    ].join(' · ');
    return M3ESurfaceCard(
      padding: const EdgeInsets.all(12),
      radius: M3ERadius.large,
      onTap: () => CloudReaderBookInfoRoute(book: book).push(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BookCover(url: coverUrl, width: 56, height: 76, borderRadius: 12),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  book.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.m3eText.titleMediumEmphasized.copyWith(
                    color: colors.onSurface,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                if (book.latestChapterTitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    book.latestChapterTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            tooltip: '加入书架',
            icon: const Icon(HugeIcons.strokeRoundedAdd01, size: 20),
            onPressed: () async {
              final success = await viewModel.addToShelf(book);
              if (!context.mounted) return;
              DialogUtil.snackBar(success ? '已加入云端书架' : '加入书架失败');
            },
          ),
        ],
      ),
    );
  }
}
