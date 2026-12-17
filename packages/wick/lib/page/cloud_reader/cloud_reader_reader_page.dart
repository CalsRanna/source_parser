import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/component/reader/layout/reader_layout_config.dart';
import 'package:wick/component/reader/reader_view.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/design/design.dart';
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

IconData _iconForCloudSlot(LayoutSlot slot) {
  return switch (slot) {
    LayoutSlot.audio => HugeIcons.strokeRoundedHeadphones,
    LayoutSlot.cache => HugeIcons.strokeRoundedDownload04,
    LayoutSlot.catalogue => HugeIcons.strokeRoundedMenu01,
    LayoutSlot.darkMode => HugeIcons.strokeRoundedMoon02,
    LayoutSlot.forceRefresh => HugeIcons.strokeRoundedRefresh,
    LayoutSlot.information => HugeIcons.strokeRoundedBook01,
    LayoutSlot.more => HugeIcons.strokeRoundedMoreVertical,
    LayoutSlot.nextChapter => HugeIcons.strokeRoundedNext,
    LayoutSlot.previousChapter => HugeIcons.strokeRoundedPrevious,
    LayoutSlot.source => HugeIcons.strokeRoundedExchange01,
    LayoutSlot.theme => HugeIcons.strokeRoundedTextFont,
    LayoutSlot.replacement => HugeIcons.strokeRoundedSearchReplace,
  };
}

String _labelForCloudSlot(LayoutSlot slot) {
  return switch (slot) {
    LayoutSlot.audio => '朗读',
    LayoutSlot.cache => '缓存',
    LayoutSlot.catalogue => '目录',
    LayoutSlot.darkMode => '夜间模式',
    LayoutSlot.forceRefresh => '强制刷新',
    LayoutSlot.information => '书籍信息',
    LayoutSlot.more => '更多',
    LayoutSlot.nextChapter => '下一章',
    LayoutSlot.previousChapter => '上一章',
    LayoutSlot.source => '切换书源',
    LayoutSlot.theme => '主题',
    LayoutSlot.replacement => '替换',
  };
}

LayoutSlot? _resolveCloudSlot(String name) {
  for (final value in LayoutSlot.values) {
    if (value.name == name) return value;
  }
  return null;
}

class _CloudReaderOverlayView extends StatelessWidget {
  final CloudBookEntity book;
  final bool isDarkMode;
  final VoidCallback? onBarrierTap;
  final VoidCallback? onCatalogue;
  final VoidCallback? onDarkMode;
  final VoidCallback? onNext;
  final VoidCallback? onPrevious;
  final VoidCallback? onSource;
  final VoidCallback? onRefresh;

  const _CloudReaderOverlayView({
    required this.book,
    required this.isDarkMode,
    this.onBarrierTap,
    this.onCatalogue,
    this.onDarkMode,
    this.onNext,
    this.onPrevious,
    this.onSource,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final layoutViewModel = GetIt.instance.get<LayoutViewModel>();
    return Watch((context) {
      final layout = layoutViewModel.layout.value;
      final allSlots = [
        layout.slot0,
        layout.slot1,
        layout.slot2,
        layout.slot3,
        layout.slot4,
        layout.slot5,
        layout.slot6,
      ];
      if (allSlots.every((slot) => slot.isEmpty)) {
        return const SizedBox.shrink();
      }
      final vibrant = context.m3eAppearance.readerToolbarVibrant;
      final topSlots = [
        layout.slot0,
        layout.slot1,
      ].where((slot) => slot.isNotEmpty).toList();
      final bottomSlots = [
        layout.slot2,
        layout.slot3,
        layout.slot4,
        layout.slot5,
      ].where((slot) => slot.isNotEmpty).toList();
      return Stack(
        fit: StackFit.expand,
        children: [
          M3EInkWell(onTap: onBarrierTap, child: const SizedBox.expand()),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Row(
                  children: [
                    Expanded(child: _CloudTitlePill(title: book.name)),
                    if (topSlots.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      M3EFloatingToolbar(
                        vibrant: vibrant,
                        actions: [
                          for (final slot in topSlots)
                            _actionFor(context, slot),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (layout.slot6.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 16, bottom: 12),
                    child: _CloudFab(
                      slot: layout.slot6,
                      isDarkMode: isDarkMode,
                      onTap: () => handleTap(context, layout.slot6),
                    ),
                  ),
                if (bottomSlots.isNotEmpty)
                  Center(
                    child: M3EDock(
                      child: M3EFloatingToolbar(
                        vibrant: vibrant,
                        actions: [
                          for (final slot in bottomSlots)
                            slot == LayoutSlot.more.name
                                ? M3EToolbarAction(
                                    icon: HugeIcons.strokeRoundedMoreVertical,
                                    label: '更多',
                                    onTap: () =>
                                        _showMoreSheet(context, layout),
                                  )
                                : _actionFor(context, slot),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    });
  }

  M3EToolbarAction _actionFor(BuildContext context, String slot) {
    final layoutSlot = _resolveCloudSlot(slot);
    final darkMode = layoutSlot == LayoutSlot.darkMode;
    return M3EToolbarAction(
      icon: darkMode && isDarkMode
          ? HugeIcons.strokeRoundedSun03
          : (layoutSlot == null
                ? HugeIcons.strokeRoundedMoreVertical
                : _iconForCloudSlot(layoutSlot)),
      label: layoutSlot == null ? slot : _labelForCloudSlot(layoutSlot),
      selected: darkMode && isDarkMode,
      onTap: () => handleTap(context, slot),
    );
  }

  void handleTap(BuildContext context, String slot) {
    final layoutSlot = _resolveCloudSlot(slot);
    switch (layoutSlot) {
      case LayoutSlot.catalogue:
        onCatalogue?.call();
      case LayoutSlot.forceRefresh:
        onRefresh?.call();
      case LayoutSlot.nextChapter:
        onNext?.call();
      case LayoutSlot.previousChapter:
        onPrevious?.call();
      case LayoutSlot.source:
        onSource?.call();
      case LayoutSlot.darkMode:
        onDarkMode?.call();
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
      case null:
        break;
    }
  }

  void _showMoreSheet(BuildContext context, Layout layout) {
    final used = {
      layout.slot0,
      layout.slot1,
      layout.slot2,
      layout.slot3,
      layout.slot4,
      layout.slot5,
      layout.slot6,
    };
    const supported = [
      LayoutSlot.catalogue,
      LayoutSlot.previousChapter,
      LayoutSlot.nextChapter,
      LayoutSlot.source,
      LayoutSlot.darkMode,
      LayoutSlot.forceRefresh,
      LayoutSlot.theme,
    ];
    final remaining = supported
        .where((value) => !used.contains(value.name))
        .toList();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: remaining.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    '所有可用操作都已放置在工具栏中',
                    textAlign: TextAlign.center,
                    style: Theme.of(sheetContext).textTheme.bodyMedium,
                  ),
                )
              : M3ESegmentedListSection(
                  padding: EdgeInsets.zero,
                  children: [
                    for (final slot in remaining)
                      M3ESegmentedListTile(
                        leading: M3ESegmentedLead(
                          icon: _iconForCloudSlot(slot),
                        ),
                        titleText: _labelForCloudSlot(slot),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          handleTap(context, slot.name);
                        },
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _CloudTitlePill extends StatelessWidget {
  final String title;
  const _CloudTitlePill({required this.title});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: motion.eInk ? colors.surface : colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(9999),
        border: motion.eInk
            ? Border.all(color: colors.outline, width: 1.5)
            : null,
      ),
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.m3eText.titleMediumEmphasized.copyWith(
          color: colors.onSurface,
        ),
      ),
    );
  }
}

class _CloudFab extends StatelessWidget {
  final String slot;
  final bool isDarkMode;
  final VoidCallback onTap;

  const _CloudFab({
    required this.slot,
    required this.isDarkMode,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final resolved = _resolveCloudSlot(slot);
    final darkMode = resolved == LayoutSlot.darkMode;
    final icon = darkMode && isDarkMode
        ? HugeIcons.strokeRoundedSun03
        : (resolved == null
              ? HugeIcons.strokeRoundedMoreVertical
              : _iconForCloudSlot(resolved));
    final label = resolved == null ? slot : _labelForCloudSlot(resolved);
    final vibrant = context.m3eAppearance.readerToolbarVibrant;
    final bg = vibrant ? colors.tertiaryContainer : colors.primaryContainer;
    final fg = vibrant ? colors.onTertiaryContainer : colors.onPrimaryContainer;
    return M3ESpringEntrance(
      child: Tooltip(
        message: label,
        child: Semantics(
          button: true,
          label: label,
          child: Material(
            color: motion.eInk ? colors.surface : bg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: motion.eInk
                  ? BorderSide(color: colors.outline, width: 1.5)
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox(
                width: 56,
                height: 56,
                child: Icon(
                  icon,
                  size: 24,
                  color: motion.eInk ? colors.onSurface : fg,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CloudReaderReaderPageState extends State<CloudReaderReaderPage> {
  late final viewModel = GetIt.instance.get<CloudReaderReaderViewModel>(
    param1: widget.book,
  );
  final layoutViewModel = GetIt.instance.get<LayoutViewModel>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      layoutViewModel.initSignals();
      viewModel.initSignals();
      viewModel.controller.hideUiOverlays();
    });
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
  Widget build(BuildContext context) {
    return Watch((context) {
      return Stack(
        children: [
          _buildReaderView(),
          _buildOverlay(),
          _buildSelectionEntryOverlay(),
          _buildSelectionOverlay(),
        ],
      );
    });
  }

  Widget _buildOverlay() {
    final c = viewModel.controller;
    if (c.isSelectionMode.value || !c.showOverlay.value) {
      return const SizedBox();
    }
    return _CloudReaderOverlayView(
      book: widget.book,
      isDarkMode: c.isDarkMode.value,
      onBarrierTap: c.hideUiOverlays,
      onCatalogue: () => viewModel.navigateCataloguePage(context),
      onDarkMode: () => c.toggleDarkMode(),
      onNext: c.nextChapter,
      onPrevious: c.previousChapter,
      onSource: () => viewModel.navigateSourcePage(context),
      onRefresh: c.forceRefresh,
    );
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
