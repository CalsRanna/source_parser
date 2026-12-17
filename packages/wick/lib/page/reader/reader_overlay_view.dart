import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/information_entity.dart';
import 'package:wick/page/reader/reader_cache_sheet_view.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/schema/layout.dart';
import 'package:wick/util/dialog_util.dart';
import 'package:wick/view_model/layout_view_model.dart';

IconData _iconForSlot(String slot) {
  final layoutSlot = _resolveSlot(slot);
  if (layoutSlot == null) return HugeIcons.strokeRoundedMoreVertical;
  return switch (layoutSlot) {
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

String _labelForSlot(String slot) {
  final layoutSlot = _resolveSlot(slot);
  if (layoutSlot == null) return slot;
  return switch (layoutSlot) {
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

LayoutSlot? _resolveSlot(String slot) {
  for (final value in LayoutSlot.values) {
    if (value.name == slot) return value;
  }
  return null;
}

class ReaderOverlayView extends StatelessWidget {
  final BookEntity book;
  final bool isDarkMode;
  final void Function()? onAvailableSource;
  final void Function()? onBarrierTap;
  final void Function(int)? onCached;
  final void Function()? onCatalogue;
  final void Function()? onDarkMode;
  final void Function()? onNext;
  final void Function()? onPrevious;
  final void Function()? onRefresh;
  final void Function()? onReplacement;

  const ReaderOverlayView({
    super.key,
    required this.book,
    required this.isDarkMode,
    this.onAvailableSource,
    this.onBarrierTap,
    this.onCached,
    this.onCatalogue,
    this.onDarkMode,
    this.onNext,
    this.onPrevious,
    this.onRefresh,
    this.onReplacement,
  });

  @override
  Widget build(BuildContext context) {
    final layoutViewModel = GetIt.instance.get<LayoutViewModel>();
    return Watch((context) {
      final layout = layoutViewModel.layout.value;
      final slots = [
        layout.slot0,
        layout.slot1,
        layout.slot2,
        layout.slot3,
        layout.slot4,
        layout.slot5,
        layout.slot6,
      ];
      if (slots.every((slot) => slot.isEmpty)) {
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
                    Expanded(child: _TitlePill(title: book.name)),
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
                    child: _OverlayFab(
                      icon: _iconForSlot(layout.slot6),
                      label: _labelForSlot(layout.slot6),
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

  void handleTap(BuildContext context, String slot) {
    final layoutSlot = _resolveSlot(slot);
    switch (layoutSlot) {
      case LayoutSlot.audio:
        DialogUtil.snackBar('朗读功能开发中，敬请期待');
      case LayoutSlot.cache:
        _showCacheSheet(context);
      case LayoutSlot.catalogue:
        onCatalogue?.call();
      case LayoutSlot.darkMode:
        onDarkMode?.call();
      case LayoutSlot.forceRefresh:
        onRefresh?.call();
      case LayoutSlot.information:
        _navigateBookInformation(context);
      case LayoutSlot.nextChapter:
        onNext?.call();
      case LayoutSlot.previousChapter:
        onPrevious?.call();
      case LayoutSlot.source:
        onAvailableSource?.call();
      case LayoutSlot.theme:
        unawaited(ReaderThemeRoute().push(context));
      case LayoutSlot.replacement:
        onReplacement?.call();
      case LayoutSlot.more:
      case null:
        break;
    }
  }

  M3EToolbarAction _actionFor(BuildContext context, String slot) {
    final darkMode = slot == LayoutSlot.darkMode.name;
    return M3EToolbarAction(
      icon: darkMode && isDarkMode
          ? HugeIcons.strokeRoundedSun03
          : _iconForSlot(slot),
      label: _labelForSlot(slot),
      selected: darkMode && isDarkMode,
      onTap: () => handleTap(context, slot),
    );
  }

  void _navigateBookInformation(BuildContext context) {
    final information = InformationEntity(
      book: book,
      chapters: [],
      availableSources: [],
      covers: [],
    );
    InformationRoute(information: information).push(context);
  }

  void _showCacheSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) =>
          ReaderCacheSheet(onCached: (count) => onCached?.call(count)),
    );
  }

  void _showMoreSheet(BuildContext context, Layout layout) {
    final usedValues = {
      layout.slot0,
      layout.slot1,
      layout.slot2,
      layout.slot3,
      layout.slot4,
      layout.slot5,
      layout.slot6,
    };
    final remaining = LayoutSlot.values
        .where((value) => value != LayoutSlot.more)
        .where((value) => !usedValues.contains(value.name))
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
                    '所有操作都已放置在工具栏中',
                    textAlign: TextAlign.center,
                    style: Theme.of(sheetContext).textTheme.bodyMedium,
                  ),
                )
              : M3ESegmentedListSection(
                  padding: EdgeInsets.zero,
                  children: [
                    for (final value in remaining)
                      M3ESegmentedListTile(
                        leading: M3ESegmentedLead(
                          icon: _iconForSlot(value.name),
                        ),
                        titleText: _labelForSlot(value.name),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          handleTap(context, value.name);
                        },
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _OverlayFab extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _OverlayFab({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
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

class _TitlePill extends StatelessWidget {
  final String title;

  const _TitlePill({required this.title});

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
