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
  });

  @override
  State<CatalogueListView> createState() => CatalogueListViewState();
}

class CatalogueListViewState extends State<CatalogueListView> {
  static const double itemExtent = 56;
  final controller = ScrollController();

  @override
  Widget build(BuildContext context) {
    final listView = ListView.builder(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      itemBuilder: (_, index) => _buildItem(index),
      itemCount: widget.itemCount,
      itemExtent: itemExtent,
    );
    final child = widget.onRefresh != null
        ? RefreshIndicator(onRefresh: widget.onRefresh!, child: listView)
        : listView;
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
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollToInitialIndex(),
    );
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
    if (widget.itemCount == 0) return;
    if (!controller.hasClients) return;
    final maxScrollExtent = controller.position.maxScrollExtent;
    var offset = widget.initialIndex * itemExtent;
    if (widget.scrollPosition == CatalogueScrollPosition.center) {
      final size = MediaQuery.of(context).size;
      final padding = MediaQuery.of(context).padding;
      final listViewHeight = size.height - padding.vertical - kToolbarHeight;
      offset = max(0, offset - listViewHeight / 2);
    }
    offset = offset.clamp(0, maxScrollExtent);
    controller.jumpTo(offset);
  }
}

enum CatalogueScrollPosition { top, center }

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
        ? colors.primaryContainer
        : (motion.eInk ? colors.surface : colors.surfaceContainerLow);
    final titleColor = isActive
        ? colors.onPrimaryContainer
        : (isCached ? colors.onSurface : colors.onSurfaceVariant);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.m3eHorizontalPadding,
        vertical: 2,
      ),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(M3ERadius.medium),
          side: motion.eInk
              ? BorderSide(
                  color: isActive ? colors.primary : colors.outlineVariant,
                )
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 36,
                  child: Text(
                    '$index',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: isActive
                          ? colors.onPrimaryContainer
                          : colors.onSurfaceVariant,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodyMedium?.copyWith(
                      color: titleColor,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (isActive) ...[
                  const SizedBox(width: 8),
                  Icon(
                    HugeIcons.strokeRoundedBookOpen02,
                    size: 18,
                    color: colors.primary,
                  ),
                ] else if (isCached) ...[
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
    );
  }
}
