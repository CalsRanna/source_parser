import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/component/catalogue_list_view.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/chapter_entity.dart';
import 'package:wick/page/catalogue/catalogue_view_model.dart';

@RoutePage()
class CataloguePage extends StatefulWidget {
  final BookEntity book;
  final List<ChapterEntity>? chapters;

  const CataloguePage({super.key, required this.book, this.chapters});

  @override
  State<CataloguePage> createState() => _CataloguePageState();
}

class _CataloguePageState extends State<CataloguePage> {
  final viewModel = GetIt.instance.get<CatalogueViewModel>();

  @override
  Widget build(BuildContext context) {
    final positionButton = Watch(
      (_) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Center(
          child: M3EExpressiveButton(
            label: viewModel.position.value,
            variant: M3EButtonVariant.tonal,
            height: 36,
            onPressed: viewModel.updatePosition,
          ),
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        actions: [positionButton],
        title: const Text(StringConfig.catalogue),
      ),
      body: Watch((_) {
        final chapters = viewModel.chapters.value;
        if (chapters.isEmpty) {
          return const M3EEmptyState(
            title: '还没有目录',
            subtitle: '下拉刷新，或返回详情页重新获取章节列表。',
          );
        }
        return CatalogueListView(
          key: viewModel.listKey,
          globalKey: viewModel.listKey,
          itemCount: chapters.length,
          initialIndex: viewModel.book.value.chapterIndex >= chapters.length
              ? chapters.length - 1
              : viewModel.book.value.chapterIndex,
          getTitle: (index) {
            final chapter = chapters[index];
            if (chapter.isPay) return '[付费] ${chapter.name}';
            if (chapter.isVip) return '[VIP] ${chapter.name}';
            return chapter.name;
          },
          isCached: (index) => viewModel.checkChapter(index),
          onTap: (index) => viewModel.navigateReaderPage(context, index),
          onRefresh: viewModel.refreshChapters,
        );
      }),
    );
  }

  @override
  void initState() {
    super.initState();
    viewModel.initSignals(book: widget.book, chapters: widget.chapters);
  }
}
