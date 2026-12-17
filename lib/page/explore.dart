import 'package:auto_route/auto_route.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:signals/signals_flutter.dart';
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

  Future<List<Book>> _loader(String key, int page) {
    final getIt = GetIt.instance;
    if (!getIt.isRegistered<ExploreViewModel>()) {
      return Future.value(const []);
    }
    final exploreViewModel = getIt.get<ExploreViewModel>();
    return exploreViewModel.loadCategoryPage(key, page: page);
  }

  @override
  void initState() {
    super.initState();
    viewModel.init(
      books: widget.books,
      categoryKey: widget.categoryKey,
      loader: _loader,
    );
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

  @override
  Widget build(BuildContext context) {
    final surfaceContainerHighest =
        Theme.of(context).colorScheme.surfaceContainerHighest;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Watch((context) {
        final books = viewModel.books.value;
        return EasyRefresh(
          onRefresh: () async {
            final refreshed = await viewModel.reload();
            return refreshed ? IndicatorResult.success : IndicatorResult.fail;
          },
          onLoad: () async {
            final hasMore = await viewModel.loadMore();
            return hasMore ? IndicatorResult.success : IndicatorResult.noMore;
          },
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemBuilder: (context, index) {
              return _ExploreTile(book: books[index]);
            },
            itemCount: books.length,
            separatorBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                // ignore: wick_design_lint/design_no_raw_divider
                child: Divider(
                  // ignore: wick_design_lint/design_no_alpha_color
                  color: surfaceContainerHighest.withValues(alpha: 0.25),
                  height: 1,
                ),
              );
            },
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
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final bodyMedium = textTheme.bodyMedium;
    final bodySmall = textTheme.bodySmall;
    // ignore: wick_design_lint/design_no_raw_gesture_detector
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => handleTap(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BookCover(height: 80, url: book.cover, width: 60),
          const SizedBox(width: 16),
          Expanded(
            child: SizedBox(
              height: 80,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: bodyMedium,
                  ),
                  Text(_buildSubtitle() ?? '', style: bodySmall),
                  const Spacer(),
                  Text(
                    book.introduction.replaceAll(RegExp(r'\s'), ''),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: bodyMedium,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void handleTap(BuildContext context) {
    var bookEntity = BookEntity.fromJson(book.toJson());
    var information = InformationEntity(
      book: bookEntity,
      chapters: [],
      availableSources: [],
      covers: [],
    );
    InformationRoute(information: information).push(context);
  }

  String? _buildSubtitle() {
    final spans = <String>[];
    if (book.author.isNotEmpty) {
      spans.add(book.author);
    }
    if (book.category.isNotEmpty) {
      spans.add(book.category);
    }
    if (book.status.isNotEmpty) {
      spans.add(book.status);
    }
    if (book.words.isNotEmpty) {
      spans.add(book.words);
    }
    return spans.isNotEmpty ? spans.join(' · ') : null;
  }
}
