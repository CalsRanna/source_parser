import 'dart:math';

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';

class CatalogueListView extends StatefulWidget {
  final int itemCount;
  final int initialIndex;
  final String Function(int index) getTitle;
  final Future<bool> Function(int index)? isCached;
  final void Function(int index) onTap;
  final Future<void> Function()? onRefresh;
  final bool reversed;
  final CatalogueScrollPosition scrollPosition;
  final GlobalKey<CatalogueListViewState>? globalKey;
  final double bottomInset;

  const CatalogueListView({
    super.key,
    required this.itemCount,
    required this.initialIndex,
    required this.getTitle,
    this.isCached,
    required this.onTap,
    this.onRefresh,
    this.reversed = false,
    this.scrollPosition = CatalogueScrollPosition.center,
    this.globalKey,
    this.bottomInset = 24,
  });

  @override
  State<CatalogueListView> createState() => CatalogueListViewState();
}

class CatalogueListViewState extends State<CatalogueListView> {
  static const double _estimatedItemExtent = 56;

  final controller = ScrollController();
  bool _refreshing = false;

  @override
  Widget build(BuildContext context) {
    final listView = ListView.builder(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + widget.bottomInset,
      ),
      itemBuilder: (_, index) => _buildItem(index),
      itemCount: widget.itemCount,
    );
    Widget child = listView;
    if (widget.onRefresh != null) {
      child = Stack(
        children: [
          RefreshIndicator.noSpinner(
            onRefresh: _handleRefresh,
            child: listView,
          ),
          if (_refreshing)
            Positioned(
              top: 8,
              left: context.m3eHorizontalPadding,
              right: context.m3eHorizontalPadding,
              child: const IgnorePointer(
                child: M3EWavyProgressIndicator(height: 4),
              ),
            ),
        ],
      );
    }
    return M3EResponsiveContent(
      child: Scrollbar(controller: controller, child: child),
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((i) {
      if (!mounted) return;
      _scrollToInitialIndex();
    });
  }

  void scrollToCurrent() {
    if (widget.itemCount == 0 || !controller.hasClients) return;
    final listIndex = widget.reversed
        ? widget.itemCount - 1 - widget.initialIndex
        : widget.initialIndex;
    _scrollToIndex(listIndex, center: true);
  }

  void scrollToPosition(CatalogueScrollPosition position) {
    if (!controller.hasClients) return;
    final motion = context.m3eMotion;
    final maxScrollExtent = controller.position.maxScrollExtent;
    final minScrollExtent = controller.position.minScrollExtent;
    final offset = position == CatalogueScrollPosition.top
        ? minScrollExtent
        : maxScrollExtent;
    controller.animateTo(
      offset,
      curve: motion.defaultSpatialCurve,
      duration: motion.defaultDuration,
    );
  }

  Future<void> _handleRefresh() async {
    setState(() => _refreshing = true);
    try {
      await widget.onRefresh?.call();
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Widget _buildItem(int index) {
    final displayIndex = widget.reversed ? widget.itemCount - 1 - index : index;
    final isActive = displayIndex == widget.initialIndex;
    if (widget.isCached != null) {
      return FutureBuilder(
        future: widget.isCached!(displayIndex),
        builder: (_, snapshot) => _CatalogueTile(
          index: displayIndex + 1,
          title: widget.getTitle(displayIndex),
          isActive: isActive,
          isCached: snapshot.data ?? false,
          onTap: () => widget.onTap(displayIndex),
        ),
      );
    }
    return _CatalogueTile(
      index: displayIndex + 1,
      title: widget.getTitle(displayIndex),
      isActive: isActive,
      isCached: true,
      onTap: () => widget.onTap(displayIndex),
    );
  }

  void _scrollToInitialIndex() {
    if (widget.itemCount == 0 || !controller.hasClients) return;
    final listIndex = widget.reversed
        ? widget.itemCount - 1 - widget.initialIndex
        : widget.initialIndex;
    _scrollToIndex(
      listIndex,
      center: widget.scrollPosition == CatalogueScrollPosition.center,
      animate: false,
    );
  }

  void _scrollToIndex(int index, {required bool center, bool animate = true}) {
    if (widget.itemCount == 0 || !controller.hasClients) return;
    final maxScrollExtent = controller.position.maxScrollExtent;
    var offset = index * _estimatedItemExtent;
    if (center) {
      final size = MediaQuery.of(context).size;
      final padding = MediaQuery.of(context).padding;
      final listViewHeight = size.height - padding.vertical - kToolbarHeight;
      offset = max(0, offset - listViewHeight / 2);
    }
    offset = offset.clamp(0.0, maxScrollExtent).toDouble();
    if (animate) {
      final motion = context.m3eMotion;
      controller.animateTo(
        offset,
        curve: motion.defaultSpatialCurve,
        duration: motion.defaultDuration,
      );
    } else {
      controller.jumpTo(offset);
    }
  }
}

enum CatalogueScrollPosition { top, center, bottom }

class _CatalogueTile extends StatelessWidget {
  final int index;
  final String title;
  final bool isActive;
  final bool isCached;
  final VoidCallback? onTap;

  const _CatalogueTile({
    required this.index,
    required this.title,
    this.isActive = false,
    this.isCached = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final bg = isActive
        ? colors.secondaryContainer
        : (motion.eInk ? colors.surface : colors.surfaceContainerLow);
    final titleColor = isActive
        ? colors.onSecondaryContainer
        : (isCached ? colors.onSurface : colors.onSurfaceVariant);
    final titleStyle =
        (isActive
                ? context.m3eText.bodyMediumEmphasized
                : context.textTheme.bodyMedium)
            ?.copyWith(color: titleColor);
    final indexStyle =
        (isActive
                ? context.m3eText.labelMediumEmphasized
                : context.textTheme.labelMedium)
            ?.copyWith(
              color: isActive
                  ? colors.onSecondaryContainer
                  : colors.onSurfaceVariant,
            );
    final radius = BorderRadius.circular(
      isActive ? M3ERadius.large : M3ERadius.medium,
    );
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.m3eHorizontalPadding,
        vertical: 2,
      ),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: motion.eInk
              ? BorderSide(
                  color: isActive ? colors.primary : colors.outlineVariant,
                )
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: M3EInkWell(
          onTap: onTap,
          borderRadius: radius,
          stateLayerColor: isActive
              ? colors.onSecondaryContainer
              : colors.onSurface,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 32,
                    child: isActive
                        ? Icon(
                            HugeIcons.strokeRoundedBookOpen02,
                            size: 18,
                            color: colors.onSecondaryContainer,
                          )
                        : Text('$index', style: indexStyle),
                  ),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: titleStyle,
                    ),
                  ),
                  if (isCached && !isActive) ...[
                    const SizedBox(width: 8),
                    Icon(
                      HugeIcons.strokeRoundedInboxDownload,
                      size: 16,
                      color: colors.onSurfaceVariant,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
