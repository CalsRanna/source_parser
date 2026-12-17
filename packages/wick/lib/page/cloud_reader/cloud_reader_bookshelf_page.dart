import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/component/bookshelf_list_view.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/cloud_reader/cloud_reader_bookshelf_view_model.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/service/cloud_reader_api_client.dart';
import 'package:wick/util/dialog_util.dart';
import 'package:wick/widget/book_cover.dart';

@RoutePage()
class CloudReaderBookshelfPage extends StatefulWidget {
  const CloudReaderBookshelfPage({super.key});

  @override
  State<CloudReaderBookshelfPage> createState() =>
      _CloudReaderBookshelfPageState();
}

class _CloudBookBottomSheet extends StatelessWidget {
  final String name;
  final String author;
  final String coverUrl;
  final void Function()? onDelete;

  const _CloudBookBottomSheet({
    required this.name,
    required this.author,
    required this.coverUrl,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return M3EBookActionSheet(
      title: name,
      author: author,
      cover: BookCover(url: coverUrl, width: 56, height: 75),
      actions: [
        M3EBookAction(
          icon: HugeIcons.strokeRoundedDelete02,
          label: '移出书架',
          danger: true,
          onTap: onDelete,
        ),
      ],
    );
  }
}

class _CloudReaderBookshelfPageState extends State<CloudReaderBookshelfPage> {
  final viewModel = GetIt.instance.get<CloudReaderBookshelfViewModel>();

  @override
  void initState() {
    super.initState();
    viewModel.initSignals();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          scrolledUnderElevation: 0,
          title: const Text('云阅读'),
          leading: IconButton(
            tooltip: '返回',
            onPressed: () => context.router.popForced(),
            icon: const Icon(HugeIcons.strokeRoundedArrowLeft01),
          ),
          actions: [
            IconButton(
              tooltip: '搜索',
              onPressed: () => viewModel.openSearch(context),
              icon: const Icon(HugeIcons.strokeRoundedSearch01),
            ),
            IconButton(
              tooltip: '发现',
              onPressed: () => _openExplore(context),
              icon: const Icon(HugeIcons.strokeRoundedCompass),
            ),
            Watch(
              (_) => IconButton(
                tooltip: viewModel.shelfMode.value == 'grid' ? '列表视图' : '网格视图',
                onPressed: () => viewModel.updateShelfMode(
                  viewModel.shelfMode.value == 'grid' ? 'list' : 'grid',
                ),
                icon: Icon(
                  viewModel.shelfMode.value == 'grid'
                      ? HugeIcons.strokeRoundedMenuCircle
                      : HugeIcons.strokeRoundedMenu01,
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: Watch((_) {
          final isLoading = viewModel.isLoading.value;
          final isSyncing = viewModel.isSyncing.value;
          final books = viewModel.books.value;
          final error = viewModel.error.value;
          if (isLoading && books.isEmpty) {
            return const Center(child: M3ELoadingIndicator(size: 40));
          }
          if (error.isNotEmpty && books.isEmpty) {
            return M3EEmptyState(
              title: '无法连接云端书架',
              subtitle: error,
              icon: HugeIcons.strokeRoundedCloudServer,
              action: M3EExpressiveButton(
                label: '重试',
                icon: HugeIcons.strokeRoundedRefresh,
                onPressed: viewModel.refreshBooks,
              ),
            );
          }
          return Column(
            children: [
              if (isSyncing)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    context.m3eHorizontalPadding,
                    4,
                    context.m3eHorizontalPadding,
                    4,
                  ),
                  child: const M3EWavyProgressIndicator(height: 4),
                ),
              Expanded(
                child: BookshelfListView(
                  itemCount: books.length,
                  mode: viewModel.shelfMode.value,
                  onRefresh: viewModel.refreshBooks,
                  getName: (i) => books[i].name,
                  getCover: (i) =>
                      CloudReaderApiClient().getCoverUrl(books[i].coverUrl),
                  getSubtitle: (i) {
                    final book = books[i];
                    final chapters =
                        book.totalChapterNum - (book.durChapterIndex + 1);
                    if (chapters > 0) return '$chapters章未读';
                    if (chapters == 0) return '已读完';
                    return '未找到章节';
                  },
                  getTrailing: (i) {
                    final time = books[i].latestChapterTime;
                    if (time <= 0) return null;
                    final date = DateTime.fromMillisecondsSinceEpoch(time);
                    return '${date.month}-${date.day} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
                  },
                  emptyWidget: const M3EEmptyState(
                    title: '云端书架空空如也',
                    subtitle: '去发现或搜索页添加喜欢的作品',
                    icon: HugeIcons.strokeRoundedCloudUpload,
                  ),
                  onTap: (i) => viewModel.openReader(context, i),
                  onLongPress: (i) => _showBottomSheet(context, i),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Future<void> _openExplore(BuildContext context) async {
    await CloudReaderExploreRoute().push(context);
    await viewModel.refreshBooks();
  }

  void _showBottomSheet(BuildContext context, int index) {
    HapticFeedback.heavyImpact();
    final book = viewModel.books.value[index];
    final coverUrl = CloudReaderApiClient().getCoverUrl(book.coverUrl);
    showModalBottomSheet(
      showDragHandle: true,
      context: context,
      builder: (_) => _CloudBookBottomSheet(
        name: book.name,
        author: book.author,
        coverUrl: coverUrl,
        onDelete: () {
          Navigator.of(context).pop();
          _showDeleteDialog(context, index);
        },
      ),
    );
  }

  Future<void> _showDeleteDialog(BuildContext context, int index) async {
    final result = await DialogUtil.confirm(
      '确定要从书架中删除《${viewModel.books.value[index].name}》吗？',
      title: '删除书籍',
      destructive: true,
    );
    if (result != true) return;
    await viewModel.deleteBook(index);
  }
}
