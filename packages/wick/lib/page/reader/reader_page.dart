import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart' hide Theme;
import 'package:get_it/get_it.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/component/reader/layout/reader_layout_config.dart';
import 'package:wick/component/reader/reader_view.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/page/reader/reader_cache_indicator_view.dart';
import 'package:wick/page/reader/reader_overlay_view.dart';
import 'package:wick/page/reader/reader_view_model.dart';
import 'package:wick/view_model/layout_view_model.dart';
import 'package:hugeicons/hugeicons.dart';

@RoutePage()
class ReaderPage extends StatefulWidget {
  final BookEntity book;
  const ReaderPage({super.key, required this.book});

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  late final viewModel = GetIt.instance.get<ReaderViewModel>(
    param1: widget.book,
  );
  final layoutViewModel = GetIt.instance.get<LayoutViewModel>();

  @override
  Widget build(BuildContext context) {
    return Watch((context) {
      var children = [
        _buildReaderView(),
        _buildReaderOverlay(),
        _buildSelectionEntryOverlay(),
        _buildSelectionOverlay(),
        _buildReaderCacheIndicator(),
      ];
      return Stack(children: children);
    });
  }

  @override
  void deactivate() {
    viewModel.syncBookshelf();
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

  Widget _buildReaderCacheIndicator() {
    if (!viewModel.showCacheIndicator.value) return const SizedBox();
    var indicator = Padding(
      padding: EdgeInsets.only(right: 8.0),
      child: ReaderCacheIndicatorView(progress: viewModel.progress.value),
    );
    return Align(alignment: Alignment.centerRight, child: indicator);
  }

  Widget _buildReaderOverlay() {
    final c = viewModel.controller;
    if (c.isSelectionMode.value || !c.showOverlay.value) {
      return const SizedBox();
    }
    return ReaderOverlayView(
      book: widget.book,
      isDarkMode: c.isDarkMode.value,
      onBarrierTap: c.hideUiOverlays,
      onCached: (amount) => viewModel.downloadChapters(context, amount),
      onCatalogue: () => viewModel.navigateCataloguePage(context),
      onDarkMode: () => c.toggleDarkMode(),
      onNext: c.nextChapter,
      onPrevious: c.previousChapter,
      onAvailableSource: () => viewModel.navigateAvailableSourcePage(context),
      onRefresh: c.forceRefresh,
      onReplacement: () => viewModel.navigateReplacementPage(context),
    );
  }

  Widget _buildReaderView() {
    final c = viewModel.controller;
    return Watch((context) {
      return LayoutBuilder(
        builder: (context, constraints) {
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
            var error = c.error.value;
            return ReaderView(
              errorText: error.isNotEmpty ? error : null,
              isLoading: c.currentChapterLayout.value.isEmpty,
              battery: c.battery.value,
              eInkMode: c.eInkMode.value,
              renderConfig: c.renderConfig,
              selectionEnabled: c.isSelectionMode.value,
              pageTurnMode: c.pageTurnMode.value,
              pageCount: c.pageCount.value,
              controller: c.pageTurnController,
              onLongPress: c.enterSelectionMode,
              onRetry: c.retry,
              onTapUp: c.turnPage,
              getPageData: c.getPageData,
            );
          });
        },
      );
    });
  }

  Widget _buildSelectionEntryOverlay() {
    final c = viewModel.controller;
    if (c.isSelectionMode.value || !c.showOverlay.value) {
      return const SizedBox();
    }
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Align(
          alignment: Alignment.topRight,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const SizedBox(height: 64),
              M3EExpressiveButton(
                label: StringConfig.enterSelection,
                icon: HugeIcons.strokeRoundedCursorMagicSelection02,
                variant: M3EButtonVariant.tonal,
                height: 40,
                onPressed: c.enterSelectionMode,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSelectionOverlay() {
    final c = viewModel.controller;
    if (!c.isSelectionMode.value) return const SizedBox();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Align(
          alignment: Alignment.topRight,
          child: M3EExpressiveButton(
            label: StringConfig.exitSelection,
            icon: HugeIcons.strokeRoundedTick02,
            height: 40,
            onPressed: c.exitSelectionMode,
          ),
        ),
      ),
    );
  }
}
