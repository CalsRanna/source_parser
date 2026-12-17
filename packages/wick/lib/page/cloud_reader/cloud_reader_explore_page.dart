import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/cloud_explore_entity.dart';
import 'package:wick/page/cloud_reader/cloud_reader_explore_view_model.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/service/cloud_reader_api_client.dart';
import 'package:wick/widget/book_cover.dart';

@RoutePage()
class CloudReaderExplorePage extends StatefulWidget {
  const CloudReaderExplorePage({super.key});

  @override
  State<CloudReaderExplorePage> createState() => _CloudReaderExplorePageState();
}

class _Banner extends StatefulWidget {
  final List<CloudExploreBook> books;

  const _Banner({super.key, required this.books});

  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> {
  late final PageController controller;

  @override
  void initState() {
    super.initState();
    controller = PageController(viewportFraction: 0.88);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final books = widget.books.take(6).toList();
    if (books.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 200,
      child: PageView.builder(
        controller: controller,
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
          child: _BannerTile(book: books[index]),
        ),
      ),
    );
  }
}

class _BannerTile extends StatelessWidget {
  final CloudExploreBook book;

  const _BannerTile({required this.book});

  @override
  Widget build(BuildContext context) {
    final white = M3EColorTokens.coverForeground;
    final scrim = M3EColorTokens.coverScrim;
    final coverUrl = CloudReaderApiClient().getCoverUrl(book.coverUrl);
    return ClipRRect(
      borderRadius: BorderRadius.circular(M3ERadius.extraLarge),
      child: M3EInkWell(
        borderRadius: BorderRadius.circular(M3ERadius.extraLarge),
        onTap: () => _openBookInfo(context),
        child: Stack(
          fit: StackFit.expand,
          children: [
            BookCover(
              url: coverUrl,
              width: double.infinity,
              height: double.infinity,
              borderRadius: 0,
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
                  if (book.kind.isNotEmpty)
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
                        book.kind,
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

  void _openBookInfo(BuildContext context) {
    CloudReaderBookInfoRoute(book: book.toSearchBook()).push(context);
  }
}

class _CloudReaderExplorePageState extends State<CloudReaderExplorePage> {
  final viewModel = GetIt.instance.get<CloudReaderExploreViewModel>();

  @override
  void initState() {
    super.initState();
    viewModel.loadSources();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: const Text('书海'),
        actions: [_buildSourceSelector()],
      ),
      body: Watch((_) {
        final results = viewModel.results.value;
        if (viewModel.isLoading.value && results.isEmpty) {
          return const Center(child: M3ELoadingIndicator(size: 40));
        }
        if (viewModel.error.value.isNotEmpty && results.isEmpty) {
          return M3EEmptyState(
            title: '加载书海失败',
            subtitle: viewModel.error.value,
            icon: HugeIcons.strokeRoundedCompass,
            action: M3EExpressiveButton(
              label: '重试',
              icon: HugeIcons.strokeRoundedRefresh,
              onPressed: viewModel.loadSources,
            ),
          );
        }
        return _buildBody(results);
      }),
    );
  }

  Widget _buildBody(List<CloudExploreResult> results) {
    if (results.isEmpty) {
      return const M3EEmptyState(
        title: '暂无书籍',
        subtitle: '当前书源没有返回发现内容，换一个书源试试。',
        icon: HugeIcons.strokeRoundedCompass,
      );
    }
    return M3EResponsiveContent(
      child: RefreshIndicator(
        onRefresh: viewModel.loadAllCategories,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(top: 4, bottom: 24),
          children: [
            for (final result in results)
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: _itemBuilder(result),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSourceSelector() {
    return Watch((context) {
      final sources = viewModel.sources.value;
      if (sources.isEmpty) return const SizedBox.shrink();
      return IconButton(
        tooltip: '筛选书源',
        onPressed: () => _showSourceBottomSheet(context, sources),
        icon: const Icon(HugeIcons.strokeRoundedFilter),
      );
    });
  }

  Widget _itemBuilder(CloudExploreResult result) {
    return switch (result.layout) {
      'banner' => _Banner(key: ValueKey(result.title), books: result.books),
      'card' => _List(
        key: ValueKey(result.title),
        books: result.books,
        title: result.title,
      ),
      'grid' => _Grid(
        key: ValueKey(result.title),
        books: result.books,
        title: result.title,
      ),
      _ => const SizedBox.shrink(),
    };
  }

  void _showSourceBottomSheet(
    BuildContext context,
    List<CloudExploreSource> sources,
  ) {
    showModalBottomSheet(
      showDragHandle: true,
      context: context,
      builder: (sheetContext) => Watch(
        (_) => SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: M3ESegmentedListSection(
              label: '选择书源',
              children: [
                for (final source in sources)
                  M3ESegmentedListTile(
                    leading: M3ESegmentedLead(
                      icon: HugeIcons.strokeRoundedSourceCodeCircle,
                      selected:
                          viewModel.selectedSource.value?.bookSourceUrl ==
                          source.bookSourceUrl,
                    ),
                    titleText: source.bookSourceName,
                    selected:
                        viewModel.selectedSource.value?.bookSourceUrl ==
                        source.bookSourceUrl,
                    trailing:
                        viewModel.selectedSource.value?.bookSourceUrl ==
                            source.bookSourceUrl
                        ? Icon(
                            HugeIcons.strokeRoundedTick02,
                            size: 20,
                            color: Theme.of(sheetContext).colorScheme.primary,
                          )
                        : null,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      viewModel.selectSource(source);
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  final List<CloudExploreBook> books;
  final String title;

  const _Grid({super.key, required this.books, required this.title});

  @override
  Widget build(BuildContext context) {
    final itemCount = books.length < 8 ? books.length : 8;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.m3eHorizontalPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: context.m3eText.titleLargeEmphasized.copyWith(
              color: context.colorScheme.onSurface,
            ),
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
}

class _GridTile extends StatelessWidget {
  final CloudExploreBook book;

  const _GridTile({required this.book});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final coverUrl = CloudReaderApiClient().getCoverUrl(book.coverUrl);
    final subtitle = [
      if (book.author.isNotEmpty) book.author,
      if (book.kind.isNotEmpty) book.kind,
    ].join(' · ');
    return M3EInkWell(
      borderRadius: BorderRadius.circular(M3ERadius.medium),
      onTap: () => _openBookInfo(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 3 / 4,
            child: BookCover(
              url: coverUrl,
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
        ],
      ),
    );
  }

  void _openBookInfo(BuildContext context) {
    CloudReaderBookInfoRoute(book: book.toSearchBook()).push(context);
  }
}

class _List extends StatelessWidget {
  final List<CloudExploreBook> books;
  final String title;

  const _List({super.key, required this.books, required this.title});

  @override
  Widget build(BuildContext context) {
    final itemCount = books.length < 3 ? books.length : 3;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.m3eHorizontalPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: context.m3eText.titleLargeEmphasized.copyWith(
              color: context.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          M3ESurfaceCard(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                for (var i = 0; i < itemCount; i++) ...[
                  if (i > 0) const SizedBox(height: 4),
                  _ListTile(book: books[i]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ListTile extends StatelessWidget {
  final CloudExploreBook book;

  const _ListTile({required this.book});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final coverUrl = CloudReaderApiClient().getCoverUrl(book.coverUrl);
    final subtitle = [
      if (book.author.isNotEmpty) book.author,
      if (book.kind.isNotEmpty) book.kind,
      if (book.wordCount.isNotEmpty) book.wordCount,
    ].join(' · ');
    final intro = book.intro.replaceAll(RegExp(r'\s+'), '');
    return M3EInkWell(
      borderRadius: BorderRadius.circular(M3ERadius.medium),
      onTap: () => _openBookInfo(context),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BookCover(url: coverUrl, width: 60, height: 80, borderRadius: 12),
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

  void _openBookInfo(BuildContext context) {
    CloudReaderBookInfoRoute(book: book.toSearchBook()).push(context);
  }
}
