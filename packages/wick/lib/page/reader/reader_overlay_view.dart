import 'dart:async';

import 'package:flutter/material.dart';
import 'package:wick/component/reader/reader_overlay_shell.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/information_entity.dart';
import 'package:wick/page/reader/reader_cache_sheet_view.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/schema/layout.dart';
import 'package:wick/util/dialog_util.dart';

class ReaderOverlayView extends StatelessWidget {
  final BookEntity book;
  final bool isDarkMode;
  final bool visible;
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
    required this.visible,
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
    return ReaderOverlayShell(
      title: book.name,
      isDarkMode: isDarkMode,
      visible: visible,
      supportedSlots: LayoutSlot.values
          .where((slot) => slot != LayoutSlot.more)
          .toList(),
      onBarrierTap: onBarrierTap,
      emptyMoreTitle: '所有操作都已放置在工具栏中',
      onSlotTap: (slot) => _handleSlot(context, slot),
    );
  }

  void _handleSlot(BuildContext context, LayoutSlot slot) {
    switch (slot) {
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
        break;
    }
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
}
