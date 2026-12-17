import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/component/reader/layout/reader_layout_config.dart';
import 'package:wick/component/reader/reader_controller.dart';
import 'package:wick/component/reader/reader_overlay_shell.dart';
import 'package:wick/component/reader/reader_view.dart';
import 'package:wick/model/cloud_book_entity.dart';
import 'package:wick/page/cloud_reader/cloud_reader_reader_view_model.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/schema/layout.dart';
import 'package:wick/util/dialog_util.dart';
import 'package:wick/view_model/layout_view_model.dart';

@RoutePage()
class CloudReaderReaderPage extends StatefulWidget {
  final CloudBookEntity book;
  const CloudReaderReaderPage({super.key, required this.book});

  @override
  State<CloudReaderReaderPage> createState() => _CloudReaderReaderPageState();
}

class _CloudReaderReaderPageState extends State<CloudReaderReaderPage> {
  late final viewModel = GetIt.instance.get<CloudReaderReaderViewModel>(
    param1: widget.book,
  );
  final layoutViewModel = GetIt.instance.get<LayoutViewModel>();

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Watch((context) {
        return Stack(
          fit: StackFit.expand,
          children: [_buildReaderView(), _buildOverlay()],
        );
      }),
    );
  }

  @override
  void deactivate() {
    viewModel.syncProgress();
    viewModel.controller.showUiOverlays();
    super.deactivate();
  }

  @override
  void dispose() {
    viewModel.controller.pageTurnController.dispose();
    viewModel.controller.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      layoutViewModel.initSignals();
      viewModel.initSignals();
      viewModel.controller.hideUiOverlays();
    });
  }

  Widget _buildOverlay() {
    final c = viewModel.controller;
    return ReaderOverlayShell(
      title: widget.book.name,
      isDarkMode: c.isDarkMode.value,
      visible: c.showOverlay.value,
      supportedSlots: const [
        LayoutSlot.catalogue,
        LayoutSlot.previousChapter,
        LayoutSlot.nextChapter,
        LayoutSlot.source,
        LayoutSlot.darkMode,
        LayoutSlot.forceRefresh,
        LayoutSlot.theme,
      ],
      onBarrierTap: c.hideUiOverlays,
      emptyMoreTitle: '所有可用操作都已放置在工具栏中',
      onSlotTap: (slot) => _handleSlot(slot, c),
    );
  }

  void _handleSlot(LayoutSlot slot, ReaderController c) {
    switch (slot) {
      case LayoutSlot.catalogue:
        viewModel.navigateCataloguePage(context);
      case LayoutSlot.forceRefresh:
        c.forceRefresh();
      case LayoutSlot.nextChapter:
        c.nextChapter();
      case LayoutSlot.previousChapter:
        c.previousChapter();
      case LayoutSlot.source:
        viewModel.navigateSourcePage(context);
      case LayoutSlot.darkMode:
        c.toggleDarkMode();
      case LayoutSlot.theme:
        ReaderThemeRoute().push(context);
      case LayoutSlot.audio:
        DialogUtil.snackBar('云端阅读暂不支持朗读');
      case LayoutSlot.cache:
        DialogUtil.snackBar('云端章节缓存由服务端管理');
      case LayoutSlot.information:
        DialogUtil.snackBar('云端书籍信息请在书架页面查看');
      case LayoutSlot.replacement:
        DialogUtil.snackBar('云端阅读暂不支持替换规则');
      case LayoutSlot.more:
        break;
    }
  }

  Widget _buildReaderView() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final c = viewModel.controller;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          c.updateLayoutConfig(
            ReaderLayoutConfig(
              locale: Localizations.maybeLocaleOf(context),
              textDirection: Directionality.of(context),
              textHeightBehavior: DefaultTextHeightBehavior.maybeOf(context),
              textScaleFactor: MediaQuery.textScalerOf(context).scale(1),
            ),
          );
          c.updateViewportSize(constraints.biggest);
        });
        return Watch((context) {
          final error = c.error.value;
          return ReaderView(
            errorText: error.isNotEmpty ? error : null,
            isLoading: c.currentChapterLayout.value.isEmpty,
            battery: c.battery.value,
            eInkMode: c.eInkMode.value,
            renderConfig: c.renderConfig,
            pageTurnMode: c.pageTurnMode.value,
            pageCount: c.pageCount.value,
            controller: c.pageTurnController,
            onRetry: c.retry,
            onTapUp: c.turnPage,
            getPageData: c.getPageData,
          );
        });
      },
    );
  }
}
