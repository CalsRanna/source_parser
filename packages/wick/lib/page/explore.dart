import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/information_entity.dart';
import 'package:wick/page/explore_list_view_model.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/schema/book.dart';
import 'package:wick/view_model/explore_view_model.dart';
import 'package:wick/widget/book_cover.dart';

@RoutePage()
class ExploreListPage extends StatefulWidget {
  final List<Book> books;
  final String title;

  /// 分类标识（发现分类地址），用于继续加载后续页。
  final String categoryKey;

  const ExploreListPage({
    super.key,
    required this.books,
    required this.title,
    this.categoryKey = '',
  });

  @override
  State<ExploreListPage> createState() => _ExploreListPageState();
}

class _ExploreListPageState extends State<ExploreListPage> {
  final viewModel = GetIt.instance.get<ExploreListViewModel>();
  final ScrollController _scrollController = ScrollController();

  Future<List<Book>> _loader(String key, int page) {
    final getIt = GetIt.instance;
    if (!getIt.isRegistered<ExploreViewModel>()) {
      return Future.value(const []);
    }
    return getIt.get<ExploreViewModel>().loadCategoryPage(key, page: page);
  }

  @override
  void initState() {
    super.initState();
    viewModel.init(
      books: widget.books,
      categoryKey: widget.categoryKey,
      loader: _loader,
    );
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 280) {
      viewModel.loadMore();
    }
  }

  @override
  void didUpdateWidget(covariant ExploreListPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categoryKey != widget.categoryKey ||
        oldWidget.books != widget.books) {
      viewModel.init(
        books: widget.books,
        categoryKey: widget.categoryKey,
        loader: _loader,
      );
    }
  }

  Future<void> _refresh() async {
    await viewModel.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: Text(widget.title),
      ),
      body: Watch((_) {
        final books = viewModel.books.value;
        final loadingMore = viewModel.loadingMore.value;
        if (books.isEmpty) {
          return const M3EEmptyState(
            title: '这里还没有书',
            subtitle: '稍后下拉刷新，或返回发现页看看其他分类。',
            icon: HugeIcons.strokeRoundedBookOpen01,
          );
        }
        return M3EResponsiveContent(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    context.m3eHorizontalPadding,
                    8,
                    context.m3eHorizontalPadding,
                    8,
                  ),
                  sliver: SliverList.separated(
                    itemCount: books.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) =>
                        _ExploreTile(book: books[index]),
                  ),
                ),
                if (loadingMore)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(child: M3ELoadingIndicator(size: 28)),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
              ],
            ),
          ),
        );
      }),
    );
  }
}

class _ExploreTile extends StatelessWidget {
  final Book book;

  const _ExploreTile({required this.book});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final subtitle = _subtitle(book);
    final intro = book.introduction.replaceAll(RegExp(r'\s+'), '');
    return M3ESurfaceCard(
      padding: const EdgeInsets.all(12),
      radius: M3ERadius.large,
      onTap: () => _openBook(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BookCover(url: book.cover, width: 64, height: 88, borderRadius: 12),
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
                if (intro.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    intro,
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
        ],
      ),
    );
  }

  void _openBook(BuildContext context) {
    final bookEntity = BookEntity.fromJson(book.toJson());
    final information = InformationEntity(
      book: bookEntity,
      chapters: [],
      availableSources: [],
      covers: [],
    );
    InformationRoute(information: information).push(context);
  }
}

String _subtitle(Book book) {
  return [
    if (book.author.isNotEmpty) book.author,
    if (book.category.isNotEmpty) book.category,
    if (book.status.isNotEmpty) book.status,
    if (book.words.isNotEmpty) book.words,
  ].join(' · ');
}
