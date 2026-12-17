import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/schema/layout.dart';
import 'package:wick/view_model/layout_view_model.dart';

IconData _iconForSlot(LayoutSlot slot, {required bool isDarkMode}) {
  if (slot == LayoutSlot.darkMode && isDarkMode) {
    return HugeIcons.strokeRoundedSun03;
  }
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

String _labelForSlot(LayoutSlot slot) {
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

LayoutSlot? _resolveSlot(String value) {
  for (final slot in LayoutSlot.values) {
    if (slot.name == value) return slot;
  }
  return null;
}

/// 本地与云端阅读器共用的呼出浮层框架：
/// 遮罩淡入 + 顶栏从上、底栏从下弹簧进出场 + 顶栏标准 AppBar + 底部 Floating Toolbar。
class ReaderOverlayShell extends StatelessWidget {
  final String title;
  final bool isDarkMode;
  final bool visible;
  final List<LayoutSlot> supportedSlots;
  final void Function(LayoutSlot slot) onSlotTap;
  final VoidCallback? onBarrierTap;
  final String emptyMoreTitle;

  const ReaderOverlayShell({
    super.key,
    required this.title,
    required this.isDarkMode,
    required this.visible,
    required this.supportedSlots,
    required this.onSlotTap,
    this.onBarrierTap,
    required this.emptyMoreTitle,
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
      final motion = context.m3eMotion;
      final colors = context.colorScheme;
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

      final appBar = AppBar(
        scrolledUnderElevation: 0,
        toolbarHeight: 64,
        title: Text(title),
        actions: [
          for (final slot in topSlots)
            _appBarAction(_actionFor(context, slot, layout)),
        ],
      );

      return IgnorePointer(
        ignoring: !visible,
        child: Stack(
          fit: StackFit.expand,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: visible ? 1 : 0),
              duration: motion.defaultDuration,
              curve: motion.defaultEffectsCurve,
              builder: (context, value, child) =>
                  Opacity(opacity: value.clamp(0.0, 1.0), child: child),
              child: M3EGestureRegion(
                onTap: onBarrierTap,
                child: ColoredBox(
                  color: M3EColorTokens.applyOpacity(colors.scrim, 0.28),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: M3ESpringEntrance(
                visible: visible,
                fromTop: true,
                child: appBar,
              ),
            ),
            if (layout.slot6.isNotEmpty || bottomSlots.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: M3ESpringEntrance(
                  visible: visible,
                  offsetY: 0.5,
                  child: M3EDock(
                    animate: false,
                    child: M3EFloatingToolbar(
                      vibrant: vibrant,
                      fab: layout.slot6.isEmpty
                          ? null
                          : _fabFor(context, layout.slot6, layout),
                      actions: [
                        for (final slot in bottomSlots)
                          _actionFor(context, slot, layout),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }

  M3EToolbarAction _actionFor(
    BuildContext context,
    String slotValue,
    Layout layout,
  ) {
    final slot = _resolveSlot(slotValue);
    if (slot == null) {
      return M3EToolbarAction(
        icon: HugeIcons.strokeRoundedMoreVertical,
        label: slotValue,
        onTap: () {},
      );
    }
    if (slot == LayoutSlot.more) {
      return M3EToolbarAction(
        icon: HugeIcons.strokeRoundedMoreVertical,
        label: _labelForSlot(slot),
        onTap: () => _showMoreSheet(context, layout),
      );
    }
    return M3EToolbarAction(
      icon: _iconForSlot(slot, isDarkMode: isDarkMode),
      label: _labelForSlot(slot),
      selected: slot == LayoutSlot.darkMode && isDarkMode,
      onTap: () => onSlotTap(slot),
    );
  }

  Widget _appBarAction(M3EToolbarAction action) {
    final icon = Icon(action.icon, size: 24);
    if (action.selected) {
      return IconButton.filledTonal(
        tooltip: action.label,
        onPressed: action.onTap,
        icon: icon,
      );
    }
    return IconButton(
      tooltip: action.label,
      onPressed: action.onTap,
      icon: icon,
    );
  }

  M3EToolbarFab _fabFor(BuildContext context, String slotValue, Layout layout) {
    final slot = _resolveSlot(slotValue);
    if (slot == null) {
      return M3EToolbarFab(
        icon: HugeIcons.strokeRoundedMoreVertical,
        label: slotValue,
        onTap: () {},
      );
    }
    if (slot == LayoutSlot.more) {
      return M3EToolbarFab(
        icon: HugeIcons.strokeRoundedMoreVertical,
        label: _labelForSlot(slot),
        onTap: () => _showMoreSheet(context, layout),
      );
    }
    return M3EToolbarFab(
      icon: _iconForSlot(slot, isDarkMode: isDarkMode),
      label: _labelForSlot(slot),
      onTap: () => onSlotTap(slot),
    );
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
    final remaining = supportedSlots
        .where((slot) => slot != LayoutSlot.more)
        .where((slot) => !used.contains(slot.name))
        .toList();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: remaining.isEmpty
              ? M3EEmptyState(
                  title: emptyMoreTitle,
                  subtitle: '可在「功能布局」中调整工具栏槽位',
                  icon: HugeIcons.strokeRoundedTick02,
                )
              : M3ESegmentedListSection(
                  padding: EdgeInsets.zero,
                  children: [
                    for (final slot in remaining)
                      M3ESegmentedListTile(
                        leading: M3ESegmentedLead(
                          icon: _iconForSlot(slot, isDarkMode: isDarkMode),
                        ),
                        titleText: _labelForSlot(slot),
                        selected: slot == LayoutSlot.darkMode && isDarkMode,
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          onSlotTap(slot);
                        },
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
