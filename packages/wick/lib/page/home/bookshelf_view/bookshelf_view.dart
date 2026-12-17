import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/component/bookshelf_list_view.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/page/home/bookshelf_view/bookshelf_view_model.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/widget/book_cover.dart';

class BookshelfView extends StatefulWidget {
  const BookshelfView({super.key});

  @override
  State<BookshelfView> createState() => _BookshelfViewState();
}

class _BookshelfViewState extends State<BookshelfView>
    with AutomaticKeepAliveClientMixin {
  final viewModel = GetIt.instance.get<BookshelfViewModel>();

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Watch((_) {
      final books = viewModel.books.value;
      final mode = viewModel.shelfMode.value;
      return SafeArea(
        bottom: false,
        child: BookshelfListView(
          itemCount: books.length,
          mode: mode,
          header: _buildHeader(context, books, mode),
          getName: (i) => books[i].name,
          getCover: (i) => books[i].cover,
          getSubtitle: (i) => _subtitle(books[i]),
          getTrailing: (i) => books[i].updatedAt,
          getProgress: (i) => _progress(books[i]),
          getUnreadBadge: (i) => _unread(books[i]),
          onTap: (i) => viewModel.navigateInformationPage(context, books[i]),
          onLongPress: (i) => viewModel.openBookBottomSheet(context, books[i]),
          onMore: (i) => viewModel.openBookBottomSheet(context, books[i]),
          onRefresh: () => viewModel.refreshSignals(context),
          emptyWidget: M3EEmptyState(
            title: '书架空空如也',
            subtitle: '去发现页逛逛，或搜索喜欢的作品',
            icon: HugeIcons.strokeRoundedBookOpen02,
            action: M3EExpressiveButton(
              label: '去搜索',
              icon: HugeIcons.strokeRoundedSearch01,
              variant: M3EButtonVariant.tonal,
              onPressed: () => SearchRoute().push(context),
            ),
          ),
        ),
      );
    });
  }

  @override
  void initState() {
    super.initState();
    viewModel.initSignals();
  }

  double _progress(BookEntity book) {
    if (book.chapterCount <= 0) return 0;
    if (book.chapterIndex == 0 && book.pageIndex == 0) return 0;
    final ratio = (book.chapterIndex + 1) / book.chapterCount;
    return (ratio * 100).clamp(0, 100);
  }

  String _unread(BookEntity book) {
    if (book.chapterCount <= 0) return '未找到章节';
    final unread = book.chapterCount - (book.chapterIndex + 1);
    if (unread <= 0) return '已读完';
    return '$unread章未读';
  }

  String _subtitle(BookEntity book) {
    if (book.chapterIndex > 0 || book.pageIndex > 0) {
      if (book.latestChapter.isNotEmpty) return book.latestChapter;
      return '读到 ${_progress(book).round()}%';
    }
    return '尚未开始阅读 · ${book.category.isEmpty ? '未分类' : book.category}';
  }

  Widget _buildHeader(
    BuildContext context,
    List<BookEntity> books,
    String mode,
  ) {
    final reading = _readingBook(books);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        M3EBigHeader(
          eyebrow: '静默画布 · 元夕书架',
          title: '书架',
          actions: [
            M3EButtonGroup<String>(
              compact: true,
              height: 40,
              selected: mode,
              onChanged: viewModel.updateShelfMode,
              items: const [
                M3EButtonGroupItem(
                  value: 'list',
                  label: '列表',
                  icon: HugeIcons.strokeRoundedListView,
                ),
                M3EButtonGroupItem(
                  value: 'grid',
                  label: '网格',
                  icon: HugeIcons.strokeRoundedGridView,
                ),
              ],
            ),
            IconButton.filledTonal(
              tooltip: '搜索',
              onPressed: () => SearchRoute().push(context),
              icon: const Icon(HugeIcons.strokeRoundedSearch01, size: 20),
            ),
            IconButton.filledTonal(
              tooltip: '新增书籍',
              onPressed: () => _addBook(context),
              icon: const Icon(HugeIcons.strokeRoundedAdd01, size: 20),
            ),
          ],
        ),
        if (reading != null) _ContinueCard(
          book: reading,
          progress: _progress(reading),
          onTap: () => viewModel.navigateReaderPage(context, reading),
        ),
        if (books.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '全部藏书 · ${books.length} 本',
                    style: context.m3eText.labelLargeEmphasized.copyWith(
                      color: context.colorScheme.primary,
                    ),
                  ),
                ),
                Text(
                  '点封面进详情 · 点 ··· 管理',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: context.colorScheme.outline,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  BookEntity? _readingBook(List<BookEntity> books) {
    if (books.isEmpty) return null;
    final inProgress = books.where((book) => _progress(book) > 0).toList()
      ..sort((a, b) => _progress(b).compareTo(_progress(a)));
    if (inProgress.isNotEmpty) return inProgress.first;
    return books.first;
  }

  Future<void> _addBook(BuildContext context) async {
    final url = await const BookFormRoute().push<String?>(context);
    if (url == null || url.isEmpty) return;
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('正在处理书籍地址…'),
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  final BookEntity book;
  final double progress;
  final VoidCallback onTap;

  const _ContinueCard({
    required this.book,
    required this.progress,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final fg = colors.onPrimaryContainer;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.m3eHorizontalPadding),
      child: M3ESurfaceCard(
        color: colors.primaryContainer,
        radius: M3ERadius.largeIncreased,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        onTap: onTap,
        child: Row(
          children: [
            BookCover(
              url: book.cover,
              width: 48,
              height: 64,
              borderRadius: 12,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    progress > 0
                        ? '上次阅读 · 读到 ${progress.round()}%'
                        : '开始阅读 · 第一本',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '《${book.name}》',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.m3eText.titleSmallEmphasized.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    book.latestChapter.isEmpty ? '尚未开始阅读' : book.latestChapter,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  M3EProgressBar(
                    value: progress / 100,
                    height: 4,
                    color: fg,
                    trackColor: M3EColorTokens.applyOpacity(fg, 0.16),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
              child: Icon(
                HugeIcons.strokeRoundedPlay,
                size: 24,
                color: colors.primaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
