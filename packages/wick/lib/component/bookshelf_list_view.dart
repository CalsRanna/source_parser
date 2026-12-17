import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';
import 'package:wick/widget/book_cover.dart';

class BookshelfListView extends StatelessWidget {
  final int itemCount;
  final String mode;
  final String Function(int index) getName;
  final String Function(int index) getCover;
  final String? Function(int index) getSubtitle;
  final String? Function(int index)? getTrailing;
  final double Function(int index)? getProgress;
  final String? Function(int index)? getUnreadBadge;
  final void Function(int index) onTap;
  final void Function(int index)? onLongPress;
  final void Function(int index)? onMore;
  final Widget? emptyWidget;
  final Widget? header;
  final Future<void> Function()? onRefresh;

  const BookshelfListView({
    super.key,
    required this.itemCount,
    this.mode = 'list',
    required this.getName,
    required this.getCover,
    required this.getSubtitle,
    this.getTrailing,
    this.getProgress,
    this.getUnreadBadge,
    required this.onTap,
    this.onLongPress,
    this.onMore,
    this.emptyWidget,
    this.header,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = M3EBreakpoints.horizontalPadding(width);
    final slivers = <Widget>[
      if (header != null) SliverToBoxAdapter(child: header),
      if (itemCount == 0)
        SliverFillRemaining(
          hasScrollBody: false,
          child:
              emptyWidget ??
              const M3EEmptyState(
                title: '书架空空如也',
                subtitle: '去发现页逛逛，或搜索喜欢的作品',
                icon: HugeIcons.strokeRoundedBookOpen02,
              ),
        )
      else if (mode == 'grid')
        _buildGridSliver(context, width, horizontal)
      else
        _buildListSliver(context, horizontal),
      const SliverToBoxAdapter(child: SizedBox(height: 24)),
    ];
    final scrollView = CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: slivers,
    );
    if (onRefresh == null) return scrollView;
    return RefreshIndicator(onRefresh: onRefresh!, child: scrollView);
  }

  SliverPadding _buildGridSliver(
    BuildContext context,
    double width,
    double horizontal,
  ) {
    final columns = M3EBreakpoints.gridColumns(width);
    const gap = 12.0;
    final coverWidth = (width - horizontal * 2 - gap * (columns - 1)) / columns;
    final coverHeight = coverWidth * 4 / 3;
    const labelHeight = 68.0;
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(horizontal, 4, horizontal, 0),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: 16,
          crossAxisSpacing: gap,
          childAspectRatio: coverWidth / (coverHeight + labelHeight),
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) => _BookshelfGridTile(
            name: getName(index),
            cover: getCover(index),
            subtitle: _gridSubtitle(index),
            coverWidth: coverWidth,
            coverHeight: coverHeight,
            onTap: () => onTap(index),
            onLongPress: onLongPress != null ? () => onLongPress!(index) : null,
            onMore: onMore != null ? () => onMore!(index) : null,
          ),
          childCount: itemCount,
        ),
      ),
    );
  }

  SliverPadding _buildListSliver(BuildContext context, double horizontal) {
    final colors = context.colorScheme;
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(horizontal, 4, horizontal, 0),
      sliver: SliverList.builder(
        itemCount: itemCount,
        itemBuilder: (context, index) {
          final progress = getProgress?.call(index) ?? 0;
          final badge = getUnreadBadge?.call(index);
          final subtitle = getSubtitle.call(index) ?? '';
          final trailing = getTrailing?.call(index);
          return Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: M3ESegmentedListTile(
              borderRadius: M3ERadius.forIndex(index, itemCount),
              onTap: () => onTap(index),
              onLongPress: onLongPress != null
                  ? () => onLongPress!(index)
                  : null,
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              leading: BookCover(
                url: getCover(index),
                width: 46,
                height: 61,
                borderRadius: 12,
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      getName(index),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.m3eText.titleMediumEmphasized.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  if (badge != null) ...[
                    const SizedBox(width: 8),
                    M3EBadge(
                      badge,
                      tiny: true,
                      tone: progress >= 100
                          ? M3EBadgeTone.neutral
                          : M3EBadgeTone.secondary,
                    ),
                  ],
                ],
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  if (trailing != null && trailing.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      trailing,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: colors.outline,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  M3EProgressBar(value: progress / 100, height: 4),
                ],
              ),
              trailing: onMore == null
                  ? null
                  : IconButton(
                      tooltip: '书籍操作',
                      onPressed: () => onMore!(index),
                      icon: Icon(
                        HugeIcons.strokeRoundedMoreVertical,
                        size: 20,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
            ),
          );
        },
      ),
    );
  }

  String _gridSubtitle(int index) {
    final progress = getProgress?.call(index) ?? 0;
    if (progress > 0 && progress < 100) {
      return '读到 ${progress.round()}%';
    }
    return getSubtitle.call(index) ?? getUnreadBadge?.call(index) ?? '';
  }
}

class _BookshelfGridTile extends StatelessWidget {
  final String name;
  final String cover;
  final String? subtitle;
  final double coverWidth;
  final double coverHeight;
  final void Function()? onTap;
  final void Function()? onLongPress;
  final void Function()? onMore;

  const _BookshelfGridTile({
    required this.name,
    required this.cover,
    this.subtitle,
    required this.coverWidth,
    required this.coverHeight,
    this.onTap,
    this.onLongPress,
    this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final coverWidget = Stack(
      children: [
        BookCover(
          url: cover,
          width: coverWidth,
          height: coverHeight,
          borderRadius: 12,
        ),
        if (onMore != null)
          Positioned(
            top: 4,
            right: 4,
            child: IconButton(
              tooltip: '书籍操作',
              onPressed: onMore,
              style: IconButton.styleFrom(
                backgroundColor: M3EColorTokens.applyOpacity(
                  M3EColorTokens.coverScrim,
                  0.5,
                ),
                foregroundColor: M3EColorTokens.coverForeground,
                minimumSize: const Size(36, 36),
                padding: EdgeInsets.zero,
                fixedSize: const Size(36, 36),
              ),
              icon: const Icon(HugeIcons.strokeRoundedMoreVertical, size: 16),
            ),
          ),
      ],
    );
    return M3EInkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          coverWidget,
          const SizedBox(height: 8),
          Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.m3eText.titleSmallEmphasized.copyWith(
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
