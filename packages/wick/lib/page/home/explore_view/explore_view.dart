import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/explore.dart';
import 'package:wick/model/information_entity.dart';
import 'package:wick/page/home/search_button.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/schema/book.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/util/dialog_util.dart';
import 'package:wick/view_model/explore_view_model.dart';
import 'package:wick/widget/book_cover.dart';

class ExploreView extends StatefulWidget {
  const ExploreView({super.key});

  @override
  State<ExploreView> createState() => _ExploreViewState();
}

class _ExploreViewState extends State<ExploreView>
    with AutomaticKeepAliveClientMixin {
  late final ExploreViewModel exploreViewModel;
  final ScrollController _scrollController = ScrollController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    exploreViewModel = GetIt.instance.get<ExploreViewModel>();
    exploreViewModel.initSignals();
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
    if (position.pixels >= position.maxScrollExtent - 320) {
      exploreViewModel.loadMore();
    }
  }

  Future<void> _handleRefresh() async {
    try {
      await exploreViewModel.refresh();
    } catch (_) {
      if (!mounted) return;
      DialogUtil.snackBar('刷新失败，请稍后重试');
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Watch((_) {
      final results = exploreViewModel.exploreBooks.value;
      final loading = exploreViewModel.loading.value;
      final loadingMore = exploreViewModel.loadingMore.value;
      final selectedId =
          exploreViewModel.settingViewModel.setting.value?.exploreSource ?? 0;
      final sources = exploreViewModel.settingViewModel.sources.value;
      final selectedSource = sources
          .where((source) => source.id == selectedId)
          .firstOrNull;
      final eyebrow = selectedSource != null
          ? '${selectedSource.name} · 发现'
          : '书海拾遗 · 发现';

      return SafeArea(
        bottom: false,
        child: M3EResponsiveContent(
          child: RefreshIndicator(
            onRefresh: _handleRefresh,
            child: CustomScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: M3EBigHeader(
                    eyebrow: eyebrow,
                    title: '发现',
                    actions: [
                      IconButton.filledTonal(
                        tooltip: '刷新发现',
                        onPressed: _handleRefresh,
                        icon: const Icon(
                          HugeIcons.strokeRoundedRefresh,
                          size: 20,
                        ),
                      ),
                      const SearchButton(),
                    ],
                  ),
                ),
                if (sources.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _SourceChips(
                      sources: sources,
                      selectedId: selectedId,
                      onSelected: (id) => exploreViewModel.selectSource(id),
                    ),
                  ),
                if (loading && results.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: M3ELoadingIndicator(size: 40)),
                  )
                else if (sources.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: M3EEmptyState(
                      title: '还没有书源',
                      subtitle: '导入 Legado 书源并选择发现地址，即可在这里探索书海。',
                      icon: HugeIcons.strokeRoundedCompass,
                      action: M3EExpressiveButton(
                        label: '前往书源管理',
                        icon: HugeIcons.strokeRoundedSourceCodeCircle,
                        onPressed: () => const SourceRoute().push(context),
                      ),
                    ),
                  )
                else if (selectedId == 0)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: M3EEmptyState(
                      title: '选择一个发现源',
                      subtitle: '在上方书源列表中选择感兴趣的书源，开始探索。',
                      icon: HugeIcons.strokeRoundedCompass01,
                    ),
                  )
                else if (results.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: M3EEmptyState(
                      title: '发现页空空如也',
                      subtitle: '该发现源暂时没有返回内容，可以稍后刷新重试。',
                      icon: HugeIcons.strokeRoundedInbox,
                      action: M3EExpressiveButton(
                        label: '重新加载',
                        icon: HugeIcons.strokeRoundedRefresh,
                        onPressed: _handleRefresh,
                      ),
                    ),
                  )
                else ...[
                  SliverList(
                    delegate: SliverChildListDelegate([
                      for (var i = 0; i < results.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 20),
                          child: _ExploreSection(
                            key: ValueKey(results[i].title),
                            result: results[i],
                            index: i,
                          ),
                        ),
                    ]),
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
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _SourceChips extends StatelessWidget {
  final List<SourceEntity> sources;
  final int selectedId;
  final ValueChanged<int> onSelected;

  const _SourceChips({
    required this.sources,
    required this.selectedId,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(
          horizontal: context.m3eHorizontalPadding,
        ),
        itemCount: sources.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final source = sources[index];
          final selected = source.id == selectedId;
          return Center(
            child: M3EExpressiveButton(
              label: source.name,
              height: 40,
              variant: selected
                  ? M3EButtonVariant.filled
                  : M3EButtonVariant.tonal,
              onPressed: () => onSelected(source.id),
            ),
          );
        },
      ),
    );
  }
}

class _ExploreSection extends StatelessWidget {
  final ExploreResult result;
  final int index;

  const _ExploreSection({super.key, required this.result, required this.index});

  @override
  Widget build(BuildContext context) {
    final layout = result.layout;
    final books = result.books;
    if (books.isEmpty) return const SizedBox.shrink();
    return switch (layout) {
      'banner' => _Banner(books: books),
      'card' => _BookListSection(
        books: books,
        title: result.title,
        categoryKey: result.key,
        icon: _iconFor(index),
      ),
      'grid' => _BookGridSection(
        books: books,
        title: result.title,
        categoryKey: result.key,
        icon: _iconFor(index),
      ),
      _ => const SizedBox.shrink(),
    };
  }

  IconData _iconFor(int index) {
    const icons = [
      HugeIcons.strokeRoundedFire,
      HugeIcons.strokeRoundedBookOpen01,
      HugeIcons.strokeRoundedAward01,
      HugeIcons.strokeRoundedCompass,
    ];
    return icons[index % icons.length];
  }
}

class _Banner extends StatefulWidget {
  final List<Book> books;

  const _Banner({required this.books});

  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> {
  late final PageController _controller;

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: 0.88);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final books = widget.books.take(6).toList();
    if (books.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 200,
      child: PageView.builder(
        controller: _controller,
        clipBehavior: Clip.none,
        itemCount: books.length,
        itemBuilder: (context, index) => Padding(
          padding: EdgeInsets.only(
            left: index == 0 ? context.m3eHorizontalPadding : 4,
            right: index == books.length - 1
                ? context.m3eHorizontalPadding
                : 4,
            top: 4,
            bottom: 8,
          ),
          child: _BannerCard(book: books[index]),
        ),
      ),
    );
  }
}

class _BannerCard extends StatelessWidget {
  final Book book;

  const _BannerCard({required this.book});

  @override
  Widget build(BuildContext context) {
    final placeholder = Image.asset(
      'asset/image/default_cover.jpg',
      fit: BoxFit.cover,
    );
    final white = M3EColorTokens.coverForeground;
    final scrim = M3EColorTokens.coverScrim;
    return ClipRRect(
      borderRadius: BorderRadius.circular(M3ERadius.extraLarge),
      child: M3EInkWell(
        borderRadius: BorderRadius.circular(M3ERadius.extraLarge),
        onTap: () => _openBook(context, book),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CachedNetworkImage(
              fit: BoxFit.cover,
              imageUrl: book.cover,
              errorWidget: (context, url, error) => placeholder,
              placeholder: (context, url) => placeholder,
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    M3EColorTokens.applyOpacity(scrim, 0),
                    M3EColorTokens.applyOpacity(scrim, 0.35),
                    M3EColorTokens.applyOpacity(scrim, 0.82),
                  ],
                  stops: const [0.3, 0.65, 1],
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (book.category.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: M3EColorTokens.applyOpacity(scrim, 0.45),
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: Text(
                        book.category,
                        style: context.m3eText.labelSmallEmphasized.copyWith(
                          color: white,
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    book.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.m3eText.headlineSmallEmphasized.copyWith(
                      color: white,
                    ),
                  ),
                  if (book.author.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      book.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: M3EColorTokens.applyOpacity(white, 0.86),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookListSection extends StatelessWidget {
  final List<Book> books;
  final String title;
  final String categoryKey;
  final IconData icon;

  const _BookListSection({
    required this.books,
    required this.title,
    required this.categoryKey,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final itemCount = min(books.length, 3);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.m3eHorizontalPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            title: title,
            icon: icon,
            onMore: () => _openMore(context),
          ),
          const SizedBox(height: 8),
          M3ESurfaceCard(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                for (var i = 0; i < itemCount; i++) ...[
                  if (i > 0) const SizedBox(height: 4),
                  _ExploreBookRow(book: books[i]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openMore(BuildContext context) {
    ExploreListRoute(
      books: books,
      title: title,
      categoryKey: categoryKey,
    ).push(context);
  }
}

class _ExploreBookRow extends StatelessWidget {
  final Book book;

  const _ExploreBookRow({required this.book});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final subtitle = _subtitle(book);
    final intro = book.introduction.replaceAll(RegExp(r'\s+'), '');
    return M3EInkWell(
      borderRadius: BorderRadius.circular(M3ERadius.medium),
      onTap: () => _openBook(context, book),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BookCover(url: book.cover, width: 60, height: 80, borderRadius: 12),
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
      ),
    );
  }
}

class _BookGridSection extends StatelessWidget {
  final List<Book> books;
  final String title;
  final String categoryKey;
  final IconData icon;

  const _BookGridSection({
    required this.books,
    required this.title,
    required this.categoryKey,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final itemCount = min(books.length, 8);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.m3eHorizontalPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            title: title,
            icon: icon,
            onMore: () => _openMore(context),
          ),
          const SizedBox(height: 8),
          M3ESurfaceCard(
            padding: const EdgeInsets.all(12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final columns = width >= 560 ? 5 : (width >= 420 ? 4 : 3);
                const spacing = 12.0;
                final itemWidth = (width - spacing * (columns - 1)) / columns;
                return Wrap(
                  spacing: spacing,
                  runSpacing: 16,
                  children: [
                    for (var i = 0; i < itemCount; i++)
                      SizedBox(
                        width: itemWidth,
                        child: _GridTile(book: books[i]),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _openMore(BuildContext context) {
    ExploreListRoute(
      books: books,
      title: title,
      categoryKey: categoryKey,
    ).push(context);
  }
}

class _GridTile extends StatelessWidget {
  final Book book;

  const _GridTile({required this.book});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final subtitle = _subtitle(book);
    return M3EInkWell(
      borderRadius: BorderRadius.circular(M3ERadius.medium),
      onTap: () => _openBook(context, book),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 3 / 4,
            child: BookCover(
              url: book.cover,
              width: double.infinity,
              height: double.infinity,
              borderRadius: 12,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            book.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.bodyMedium?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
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
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onMore;

  const _SectionHeader({
    required this.title,
    required this.icon,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        M3EShapeAvatar(
          shape: M3EExpressiveShape.burst,
          icon: icon,
          size: 32,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.m3eText.titleLargeEmphasized.copyWith(
              color: context.colorScheme.onSurface,
            ),
          ),
        ),
        const SizedBox(width: 8),
        M3EExpressiveButton(
          label: '更多',
          variant: M3EButtonVariant.text,
          height: 36,
          trailingIcon: HugeIcons.strokeRoundedArrowRight01,
          onPressed: onMore,
        ),
      ],
    );
  }
}

String _subtitle(Book book) {
  return [
    if (book.author.isNotEmpty) book.author,
    if (book.status.isNotEmpty) book.status,
    if (book.words.isNotEmpty) book.words,
  ].join(' · ');
}

void _openBook(BuildContext context, Book book) {
  final bookEntity = BookEntity.fromJson(book.toJson());
  final information = InformationEntity(
    book: bookEntity,
    chapters: [],
    availableSources: [],
    covers: [],
  );
  InformationRoute(information: information).push(context);
}
