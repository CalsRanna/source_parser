import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:source_parser/component/reader/reader_overlay_dark_mode_slot.dart';
import 'package:source_parser/config/string_config.dart';
import 'package:source_parser/model/book_entity.dart';
import 'package:source_parser/model/information_entity.dart';
import 'package:source_parser/page/reader/reader_cache_sheet_view.dart';
import 'package:source_parser/page/reader/reader_overlay_cache_slot.dart';
import 'package:source_parser/router/router.gr.dart';
import 'package:source_parser/schema/layout.dart';
import 'package:source_parser/util/dialog_util.dart';
import 'package:source_parser/view_model/layout_view_model.dart';

LayoutSlot? _resolveSlot(String slot) {
  for (final value in LayoutSlot.values) {
    if (value.name == slot) return value;
  }
  return null;
}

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
    LayoutSlot.audio => StringConfig.readAloud,
    LayoutSlot.cache => StringConfig.cache,
    LayoutSlot.catalogue => StringConfig.catalogue,
    LayoutSlot.darkMode => StringConfig.darkMode,
    LayoutSlot.forceRefresh => StringConfig.forceRefresh,
    LayoutSlot.information => StringConfig.information,
    LayoutSlot.more => StringConfig.more,
    LayoutSlot.nextChapter => StringConfig.nextChapter,
    LayoutSlot.previousChapter => StringConfig.previousChapter,
    LayoutSlot.source => StringConfig.changeSource,
    LayoutSlot.theme => StringConfig.theme,
    LayoutSlot.replacement => StringConfig.replacement,
  };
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
      if (layout.slot0.isEmpty) return const SizedBox();
      var barrier = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onBarrierTap,
        child: SizedBox(height: double.infinity, width: double.infinity),
      );
      return Scaffold(
        appBar: _buildAppBar(context, layout),
        backgroundColor: Colors.transparent,
        body: barrier,
        bottomNavigationBar: _buildBottomBar(context, layout),
        floatingActionButton: _buildFloatingButton(context, layout),
        floatingActionButtonLocation: FloatingActionButtonLocation.endContained,
      );
    });
  }

  void handleTap(
    BuildContext context,
    String slot, {
    int? count,
  }) {
    final layoutSlot = _resolveSlot(slot);
    switch (layoutSlot) {
      case LayoutSlot.audio:
        DialogUtil.snackBar(StringConfig.developing);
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
      builder: (context) => ReaderCacheSheet(
        onCached: (count) => onCached?.call(count),
      ),
      showDragHandle: true,
    );
  }

  AppBar _buildAppBar(BuildContext context, Layout layout) {
    return AppBar(
      actions: [
        _buildSlot(context, layout, layout.slot0),
        _buildSlot(context, layout, layout.slot1),
      ],
      title: Text(book.name),
    );
  }

  Widget _buildBottomBar(BuildContext context, Layout layout) {
    var children = [
      _buildSlot(context, layout, layout.slot2),
      _buildSlot(context, layout, layout.slot3),
      _buildSlot(context, layout, layout.slot4),
      _buildSlot(context, layout, layout.slot5),
    ];
    return BottomAppBar(child: Row(children: children));
  }

  Widget _buildFloatingButton(BuildContext context, Layout layout) {
    if (layout.slot6.isEmpty) return const SizedBox();
    return FloatingActionButton(
      onPressed: () => handleTap(context, layout.slot6),
      child: Icon(_iconForSlot(layout.slot6)),
    );
  }

  Widget _buildSlot(BuildContext context, Layout layout, String slot) {
    if (slot.isEmpty) return const SizedBox();
    if (slot == LayoutSlot.more.name) {
      return _OverlayMoreSlot(
        layout: layout,
        onSelected: (slot) => handleTap(context, slot),
      );
    }
    if (slot == LayoutSlot.darkMode.name) {
      return ReaderOverlayDarkModeSlot(
        isDarkMode: isDarkMode,
        onTap: onDarkMode,
      );
    }
    if (slot == LayoutSlot.cache.name) {
      return ReaderOverlayCacheSlot(onTap: onCached);
    }
    return IconButton(
      onPressed: () => handleTap(context, slot),
      icon: Icon(_iconForSlot(slot)),
    );
  }
}

class _OverlayMoreSlot extends StatelessWidget {
  final Layout layout;
  final void Function(String slot) onSelected;
  const _OverlayMoreSlot({
    required this.layout,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      alignmentOffset: Offset(0, 28),
      builder: (_, controller, __) => _builder(controller),
      menuChildren: _buildMenuChildren(),
      style: MenuStyle(alignment: Alignment.topLeft),
    );
  }

  Widget _builder(MenuController controller) {
    return IconButton(
      onPressed: () => _toggleMenu(controller),
      icon: const Icon(HugeIcons.strokeRoundedMoreVertical),
    );
  }

  List<Widget> _buildMenuChildren() {
    // Ignore `more` itself
    final usedValues = {
      layout.slot0,
      layout.slot1,
      layout.slot2,
      layout.slot3,
      layout.slot4,
      layout.slot5,
      layout.slot6,
    };
    final remainingValues = LayoutSlot.values
        .where((value) => value != LayoutSlot.more)
        .map((value) => value.name)
        .where((name) => !usedValues.contains(name))
        .toList();
    return remainingValues.map((value) {
      return MenuItemButton(
        leadingIcon: Icon(_iconForSlot(value)),
        onPressed: () => onSelected(value),
        child: Text(_labelForSlot(value)),
      );
    }).toList();
  }

  void _toggleMenu(MenuController controller) {
    if (controller.isOpen) return controller.close();
    controller.open();
  }
}
