import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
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
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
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
        final reversed = viewModel.reversed.value;
        final initialIndex =
            viewModel.book.value.chapterIndex >= chapters.length
            ? chapters.length - 1
            : viewModel.book.value.chapterIndex;
        return Stack(
          fit: StackFit.expand,
          children: [
            CatalogueListView(
              key: viewModel.listKey,
              globalKey: viewModel.listKey,
              itemCount: chapters.length,
              initialIndex: initialIndex,
              reversed: reversed,
              bottomInset: 96,
              getTitle: (index) {
                final chapter = chapters[index];
                if (chapter.isPay) return '[付费] ${chapter.name}';
                if (chapter.isVip) return '[VIP] ${chapter.name}';
                return chapter.name;
              },
              isCached: (index) => viewModel.checkChapter(index),
              onTap: (index) => viewModel.navigateReaderPage(context, index),
              onRefresh: viewModel.refreshChapters,
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: M3EDock(
                child: M3EFloatingToolbar(
                  vibrant: context.m3eAppearance.readerToolbarVibrant,
                  actions: [
                    M3EToolbarAction(
                      icon: HugeIcons.strokeRoundedArrowUpDown,
                      label: reversed ? '正序' : '倒序',
                      selected: reversed,
                      onTap: viewModel.toggleReversed,
                    ),
                    M3EToolbarAction(
                      icon: HugeIcons.strokeRoundedAlignTop,
                      label: StringConfig.toTop,
                      onTap: () => viewModel.listKey.currentState
                          ?.scrollToPosition(CatalogueScrollPosition.top),
                    ),
                    M3EToolbarAction(
                      icon: HugeIcons.strokeRoundedBookOpen02,
                      label: '定位当前章',
                      onTap: () =>
                          viewModel.listKey.currentState?.scrollToCurrent(),
                    ),
                    M3EToolbarAction(
                      icon: HugeIcons.strokeRoundedAlignBottom,
                      label: StringConfig.toBottom,
                      onTap: () => viewModel.listKey.currentState
                          ?.scrollToPosition(CatalogueScrollPosition.bottom),
                    ),
                  ],
                ),
              ),
            ),
          ],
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
