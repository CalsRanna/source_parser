import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/schema/layout.dart';
import 'package:wick/view_model/layout_view_model.dart';

@RoutePage()
class ReaderLayoutPage extends StatefulWidget {
  const ReaderLayoutPage({super.key});

  @override
  State<ReaderLayoutPage> createState() => _ReaderLayoutPageState();
}

class _SlotChoice {
  final LayoutSlot? slot;
  const _SlotChoice(this.slot);
}

class _ButtonPositionBottomSheet extends StatelessWidget {
  final String currentSlot;
  const _ButtonPositionBottomSheet({required this.currentSlot});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(
                '选择槽位功能',
                style: context.m3eText.titleLargeEmphasized.copyWith(
                  color: context.colorScheme.onSurface,
                ),
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterChip(
                  showCheckmark: false,
                  avatar: const Icon(
                    HugeIcons.strokeRoundedDashedLine02,
                    size: 18,
                  ),
                  label: const Text('空位'),
                  selected: currentSlot.isEmpty,
                  onSelected: (_) => Navigator.of(
                    context,
                  ).pop(const _SlotChoice(null)),
                ),
                for (final position in LayoutSlot.values)
                  FilterChip(
                    showCheckmark: false,
                    avatar: Icon(_iconForSlot(position), size: 18),
                    label: Text(_labelForSlot(position)),
                    selected: currentSlot == position.name,
                    onSelected: (_) => Navigator.of(
                      context,
                    ).pop(_SlotChoice(position)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

IconData _iconForSlot(LayoutSlot position) {
  return switch (position) {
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

String _labelForSlot(LayoutSlot position) {
  return switch (position) {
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

IconData _iconForSlotName(String slot) {
  if (slot.isEmpty) return HugeIcons.strokeRoundedDashedLine02;
  final match = LayoutSlot.values.where((value) => value.name == slot);
  if (match.isEmpty) return HugeIcons.strokeRoundedDashedLine02;
  return _iconForSlot(match.first);
}

String _labelForSlotName(String slot) {
  if (slot.isEmpty) return '空位';
  final match = LayoutSlot.values.where((value) => value.name == slot);
  if (match.isEmpty) return '空位';
  return _labelForSlot(match.first);
}

class _ReaderLayoutPageState extends State<ReaderLayoutPage> {
  final viewModel = GetIt.instance.get<LayoutViewModel>();

  @override
  void initState() {
    super.initState();
    viewModel.initSignals();
  }

  @override
  Widget build(BuildContext context) {
    return Watch((_) {
      final layout = viewModel.layout.value;
      final colors = context.colorScheme;
      return Scaffold(
        appBar: AppBar(
          scrolledUnderElevation: 0,
          title: const Text('阅读器布局'),
        ),
        body: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'asset/image/kraft_paper.jpg',
              fit: BoxFit.cover,
            ),
            ColoredBox(
              color: M3EColorTokens.applyOpacity(colors.surface, 0.84),
            ),
            SafeArea(
              top: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '布局预览',
                            style: context.m3eText.titleMediumEmphasized
                                .copyWith(color: colors.onSurface),
                          ),
                        ),
                        M3EFloatingToolbar(
                          actions: [
                            _slotAction(context, layout.slot0, 0),
                            _slotAction(context, layout.slot1, 1),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const M3EBadge(
                                '实时预览',
                                tone: M3EBadgeTone.secondary,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                '轻触任意槽位，\n自由编排阅读工具栏。',
                                style: context.m3eText.headlineSmallEmphasized
                                    .copyWith(color: colors.onSurface),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                '顶部两个槽位、底部四个槽位，以及一枚独立的悬浮按钮。所有更改会立即应用到阅读器浮层，空闲槽位会显示为虚线占位。',
                                style: context.textTheme.bodyMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                  height: 1.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 16, bottom: 12),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _PreviewFab(
                        icon: _iconForSlotName(layout.slot6),
                        label: _labelForSlotName(layout.slot6),
                        onTap: () => showSlotSheet(context, 6),
                      ),
                    ),
                  ),
                  M3EDock(
                    child: M3EFloatingToolbar(
                      actions: [
                        _slotAction(context, layout.slot2, 2),
                        _slotAction(context, layout.slot3, 3),
                        _slotAction(context, layout.slot4, 4),
                        _slotAction(context, layout.slot5, 5),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  M3EToolbarAction _slotAction(
    BuildContext context,
    String slot,
    int index,
  ) {
    return M3EToolbarAction(
      icon: _iconForSlotName(slot),
      label: _labelForSlotName(slot),
      onTap: () => showSlotSheet(context, index),
    );
  }

  Future<void> showSlotSheet(BuildContext context, int index) async {
    final layout = viewModel.layout.value;
    final currentSlot = switch (index) {
      0 => layout.slot0,
      1 => layout.slot1,
      2 => layout.slot2,
      3 => layout.slot3,
      4 => layout.slot4,
      5 => layout.slot5,
      6 => layout.slot6,
      _ => '',
    };
    final choice = await showModalBottomSheet<_SlotChoice>(
      context: context,
      showDragHandle: true,
      builder: (_) => _ButtonPositionBottomSheet(currentSlot: currentSlot),
    );
    if (choice == null) return;
    if (choice.slot == null) {
      await viewModel.clearSlot(index: index);
      return;
    }
    await viewModel.updateSlot(choice.slot!, index: index);
  }
}

class _PreviewFab extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _PreviewFab({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    return M3ESpringEntrance(
      child: Tooltip(
        message: label,
        child: Material(
          color: colors.primaryContainer,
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
              child: Icon(icon, size: 24, color: colors.onPrimaryContainer),
            ),
          ),
        ),
      ),
    );
  }
}
