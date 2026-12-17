import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/explore.dart';
import 'package:wick/model/information_entity.dart';
import 'package:wick/page/home/search_button.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/schema/book.dart';
import 'package:wick/schema/source.dart';
import 'package:wick/view_model/app_setting_view_model.dart';
import 'package:wick/view_model/explore_view_model.dart';
import 'package:wick/widget/book_cover.dart';
import 'package:wick/widget/loading.dart';

class ExploreView extends StatefulWidget {
  const ExploreView({super.key});

  @override
  State<ExploreView> createState() => _ExploreViewState();
}

class _Banner extends StatefulWidget {
  final List<Book> books;

  const _Banner({super.key, required this.books});

  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> {
  List<Book> books = [];
  PageController controller = PageController();

  @override
  Widget build(BuildContext context) {
    final pageView = PageView.builder(
      controller: controller,
      itemBuilder: (_, index) => _BannerTile(books[index]),
      itemCount: books.length,
    );
    return SizedBox(height: 200, child: pageView);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void handleTap(BuildContext context, int index) {
    var bookEntity = BookEntity.fromJson(books[index].toJson());
    var information = InformationEntity(
      book: bookEntity,
      chapters: [],
      availableSources: [],
      covers: [],
    );
    InformationRoute(information: information).push(context);
  }

  @override
  void initState() {
    super.initState();
    final itemCount = min(widget.books.length, 3);
    if (itemCount == 0) return;
    final limitedBooks = widget.books.sublist(0, itemCount);
    books = [widget.books[itemCount - 1], ...limitedBooks, widget.books[0]];
    controller.addListener(() {
      if (controller.page == 0) {
        controller.jumpToPage(books.length - 2);
      }
      if (controller.page == books.length - 1) {
        controller.jumpToPage(1);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      controller.jumpToPage(1);
    });
  }
}

class _BannerTile extends StatelessWidget {
  final Book book;
  const _BannerTile(this.book);

  @override
  Widget build(BuildContext context) {
    final placeholder = Image.asset(
      'asset/image/default_cover.jpg',
      fit: BoxFit.cover,
    );
    final image = CachedNetworkImage(
      fit: BoxFit.cover,
      imageUrl: book.cover,
      errorWidget: (context, url, error) => placeholder,
      placeholder: (context, url) => placeholder,
    );
    final clip = ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: image,
    );
    const edgeInsets = EdgeInsets.symmetric(horizontal: 16);
    // ignore: wick_design_lint/design_no_raw_gesture_detector
    return GestureDetector(
      onTap: () => handleTap(context),
      child: Padding(padding: edgeInsets, child: clip),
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
}

class _ExploreViewState extends State<ExploreView>
    with AutomaticKeepAliveClientMixin {
  late ExploreViewModel exploreViewModel;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    var appBar = AppBar(
      actions: [SearchButton(), _SourceSelector()],
      centerTitle: true,
      title: Text('发现'),
    );
    var body = Watch((context) {
      final results = exploreViewModel.exploreBooks.value;
      final loading = exploreViewModel.loading.value;
      if (loading) {
        return _buildLoading();
      }
      if (exploreViewModel.settingViewModel.setting.value?.exploreSource == 0) {
        return _buildData([]);
      }
      return _buildData(results);
    });
    return Scaffold(
      appBar: appBar,
      body: body,
    );
  }

  Future<void> handleRefresh() async {
    await exploreViewModel.refresh();
  }

  @override
  void initState() {
    super.initState();
    exploreViewModel = GetIt.instance.get<ExploreViewModel>();
    exploreViewModel.initSignals();
  }

  Widget _buildData(List<ExploreResult> results) {
    if (results.isEmpty) return const Center(child: Text('空空如也'));
    final listView = ListView.separated(
      itemBuilder: (context, index) => _itemBuilder(results[index]),
      itemCount: results.length,
      separatorBuilder: (context, index) => const SizedBox(height: 16),
    );
    return EasyRefresh(
      onRefresh: () => handleRefresh(),
      onLoad: () async {
        final hasMore = await exploreViewModel.loadMore();
        return hasMore ? IndicatorResult.success : IndicatorResult.noMore;
      },
      child: listView,
    );
  }

  Widget _buildLoading() => const Center(child: LoadingIndicator());

  Widget _itemBuilder(ExploreResult result) {
    final layout = result.layout;
    final books = result.books;
    final title = result.title;
    final categoryKey = result.key;
    return switch (layout) {
      'banner' => _Banner(key: ValueKey(title), books: books),
      'card' => _List(
          key: ValueKey(title),
          books: books,
          title: title,
          categoryKey: categoryKey,
        ),
      'grid' => _Grid(
          key: ValueKey(title),
          books: books,
          title: title,
          categoryKey: categoryKey,
        ),
      _ => const SizedBox(),
    };
  }
}

class _Grid extends StatelessWidget {
  final List<Book> books;
  final String title;
  final String categoryKey;
  const _Grid({
    super.key,
    required this.books,
    required this.title,
    this.categoryKey = '',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final surface = colorScheme.surface;
    final shadow = colorScheme.shadow;
    final textTheme = theme.textTheme;
    final titleLarge = textTheme.titleLarge;
    final itemCount = min(books.length, 4);
    final mediaQueryData = MediaQuery.of(context);
    final width = mediaQueryData.size.width;
    final widthPerBookCover = ((width - 16 * 4 - 8 * 3) / 4);
    final heightPerBookCover = widthPerBookCover * 4 / 3;
    const heightPerBookName = 14 * 1.2 * 2; // extra 1 for line gap
    const heightPerBookSpan = 12 * 1.2; // extra 1 for line gap
    double heightPerBook = 0;
    heightPerBook += heightPerBookCover;
    heightPerBook += heightPerBookName;
    heightPerBook += 8;
    heightPerBook += heightPerBookSpan;
    heightPerBook += 8;
    final titleStyle = titleLarge?.copyWith(fontWeight: FontWeight.bold);
    const edgeInsets = EdgeInsets.symmetric(horizontal: 16, vertical: 4);
    const buttonStyle = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size.zero),
      padding: WidgetStatePropertyAll(edgeInsets),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    final outlinedButton = OutlinedButton(
      style: buttonStyle,
      onPressed: () => handleTap(context),
      child: const Text(StringConfig.more),
    );
    final titleChildren = [
      Text(title, style: titleStyle),
      const Spacer(),
      outlinedButton
    ];
    final delegate = SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 4,
      childAspectRatio: widthPerBookCover / heightPerBook,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
    );
    final childBuilderDelegate = SliverChildBuilderDelegate(
      (_, index) => _GridTile(book: books[index]),
      childCount: itemCount,
    );
    final gridView = GridView.custom(
      gridDelegate: delegate,
      childrenDelegate: childBuilderDelegate,
      physics: const NeverScrollableScrollPhysics(),
    );
    final children = [
      Row(children: titleChildren),
      const SizedBox(height: 8),
      SizedBox(height: heightPerBook + 1, child: gridView)
    ];
    // ignore: wick_design_lint/design_no_box_shadow
    final boxShadow = BoxShadow(
      blurRadius: 16,
      // ignore: wick_design_lint/design_no_alpha_color
      color: shadow.withValues(alpha: 0.05),
      offset: const Offset(8, 8),
    );
    final boxDecoration = BoxDecoration(
      borderRadius: BorderRadius.circular(8),
      boxShadow: [boxShadow],
      color: surface,
    );
    return Container(
      decoration: boxDecoration,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      child: Column(children: children),
    );
  }

  void handleTap(BuildContext context) {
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
    final mediaQueryData = MediaQuery.of(context);
    final width = mediaQueryData.size.width;
    final widthPerBookCover = ((width - 16 * 4 - 8 * 3) / 4);
    final heightPerBookCover = widthPerBookCover * 4 / 3;
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final bodyMedium = textTheme.bodyMedium;
    final bodySmall = textTheme.bodySmall;
    final colorScheme = theme.colorScheme;
    final onSurface = colorScheme.onSurface;
    final bookCover = BookCover(
      url: book.cover,
      height: heightPerBookCover,
      width: widthPerBookCover,
    );
    const strutStyle = StrutStyle(
      fontSize: 14,
      height: 1.2,
      forceStrutHeight: true,
    );
    final title = Text(
      book.name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: bodyMedium?.copyWith(fontWeight: FontWeight.bold),
      strutStyle: strutStyle,
    );
    const authorStrutStyle = StrutStyle(
      fontSize: 12,
      height: 1.2,
      forceStrutHeight: true,
    );
    final subtitle = Text(
      _buildSubtitle() ?? '',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      // ignore: wick_design_lint/design_no_alpha_color
      style: bodySmall?.copyWith(color: onSurface.withValues(alpha: 0.5)),
      strutStyle: authorStrutStyle,
    );
    final children = [
      bookCover,
      const SizedBox(height: 8),
      title,
      const SizedBox(height: 8),
      subtitle,
    ];
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
    // ignore: wick_design_lint/design_no_raw_gesture_detector
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => handleTap(context),
      child: column,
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

class _List extends StatelessWidget {
  final List<Book> books;
  final String title;
  final String categoryKey;
  const _List({
    super.key,
    required this.books,
    required this.title,
    this.categoryKey = '',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final surface = colorScheme.surface;
    final shadow = colorScheme.shadow;
    final textTheme = theme.textTheme;
    final titleLarge = textTheme.titleLarge;
    final itemCount = min(books.length, 3);
    List<Widget> tiles = [];
    for (var i = 0; i < itemCount; i++) {
      tiles.add(_ListTile(book: books[i]));
      if (i < books.length - 1) {
        tiles.add(const SizedBox(height: 8));
      }
    }
    final titleStyle = titleLarge?.copyWith(fontWeight: FontWeight.bold);
    const edgeInsets = EdgeInsets.symmetric(horizontal: 16, vertical: 4);
    const buttonStyle = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size.zero),
      padding: WidgetStatePropertyAll(edgeInsets),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    final outlinedButton = OutlinedButton(
      style: buttonStyle,
      onPressed: () => handleTap(context),
      child: const Text(StringConfig.more),
    );
    final rowChildren = [
      Text(title, style: titleStyle),
      const Spacer(),
      outlinedButton
    ];
    final columnChildren = [
      Row(children: rowChildren),
      const SizedBox(height: 8),
      ...tiles,
    ];
    // ignore: wick_design_lint/design_no_box_shadow
    final boxShadow = BoxShadow(
      blurRadius: 16,
      // ignore: wick_design_lint/design_no_alpha_color
      color: shadow.withValues(alpha: 0.05),
      offset: const Offset(8, 8),
    );
    final boxDecoration = BoxDecoration(
      borderRadius: BorderRadius.circular(8),
      boxShadow: [boxShadow],
      color: surface,
    );
    return Container(
      decoration: boxDecoration,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      child: Column(children: columnChildren),
    );
  }

  void handleTap(BuildContext context) {
    ExploreListRoute(
      books: books,
      title: title,
      categoryKey: categoryKey,
    ).push(context);
  }
}

class _ListTile extends StatelessWidget {
  final Book book;

  const _ListTile({required this.book});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final bodyMedium = textTheme.bodyMedium;
    final bodySmall = textTheme.bodySmall;
    final colorScheme = theme.colorScheme;
    final onSurface = colorScheme.onSurface;
    final title = Text(
      book.name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: bodyMedium?.copyWith(fontWeight: FontWeight.bold),
    );
    final introduction = Text(
      book.introduction.replaceAll(RegExp(r'\s'), ''),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      // ignore: wick_design_lint/design_no_alpha_color
      style: bodyMedium?.copyWith(color: onSurface.withValues(alpha: 0.75)),
    );
    final subtitle = Text(
      _buildSubtitle() ?? '',
      // ignore: wick_design_lint/design_no_alpha_color
      style: bodySmall?.copyWith(color: onSurface.withValues(alpha: 0.5)),
    );
    final columnChildren = [
      title,
      const Spacer(),
      introduction,
      const Spacer(),
      subtitle,
    ];
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: columnChildren,
    );
    final rowChildren = [
      BookCover(height: 80, url: book.cover, width: 60),
      const SizedBox(width: 16),
      Expanded(child: SizedBox(height: 80, child: column)),
    ];
    final tile = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: rowChildren,
    );
    // ignore: wick_design_lint/design_no_raw_gesture_detector
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => handleTap(context),
      child: tile,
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

class _SourceSelector extends StatefulWidget {
  const _SourceSelector();

  @override
  State<_SourceSelector> createState() => _SourceSelectorState();
}

class _SourceSelectorState extends State<_SourceSelector> {
  @override
  Widget build(BuildContext context) {
    final settingViewModel = GetIt.instance.get<AppSettingViewModel>();
    return Watch((context) {
      final sourceEntities = settingViewModel.sources.value;
      final sources =
          sourceEntities.map((e) => Source.fromJson(e.toJson())).toList();
      final id = settingViewModel.setting.value?.exploreSource ?? 0;
      return MenuAnchor(
        alignmentOffset: Offset(-132, 12),
        builder: (_, controller, __) => _builder(controller),
        menuChildren: _buildMenuChildren(sources, id),
        style: MenuStyle(alignment: Alignment.bottomRight),
      );
    });
  }

  void handleSelect(Source source) async {
    await GetIt.instance
        .get<AppSettingViewModel>()
        .updateExploreSource(source.id);
  }

  void handleTap(MenuController controller) {
    if (controller.isOpen) return controller.close();
    controller.open();
  }

  Widget _builder(MenuController controller) {
    return IconButton(
      onPressed: () => handleTap(controller),
      icon: const Icon(HugeIcons.strokeRoundedFilter),
    );
  }

  List<Widget> _buildMenuChildren(List<Source> sources, int id) {
    if (sources.isEmpty) return const [SizedBox()];
    return sources.map((source) {
      var icon = Icon(HugeIcons.strokeRoundedTick02);
      return MenuItemButton(
        onPressed: () => handleSelect(source),
        trailingIcon: source.id == id ? icon : null,
        child: Text(source.name),
      );
    }).toList();
  }
}
