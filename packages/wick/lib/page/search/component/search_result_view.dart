import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/search_result_entity.dart';
import 'package:wick/widget/book_cover.dart';

class SearchResultView extends StatelessWidget {
  final List<SearchResultEntity> results;
  final bool isSearching;
  final void Function(SearchResultEntity)? onTap;

  const SearchResultView({
    super.key,
    required this.results,
    this.isSearching = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty && isSearching) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const M3ELoadingIndicator(size: 40),
            const SizedBox(height: 12),
            Text(
              '正在搜索书海…',
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }
    if (results.isEmpty) {
      return const M3EEmptyState(
        title: '没有找到相关书籍',
        subtitle: '换个关键词试试，或检查书源搜索规则是否可用。',
        icon: HugeIcons.strokeRoundedSearch01,
      );
    }
    return M3EResponsiveContent(
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(
          context.m3eHorizontalPadding,
          8,
          context.m3eHorizontalPadding,
          24,
        ),
        itemCount: results.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) => _Tile(
          result: results[index],
          onTap: () => onTap?.call(results[index]),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final SearchResultEntity result;
  final void Function()? onTap;

  const _Tile({required this.result, this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final book = result.book;
    final subtitle = [
      if (book.author.isNotEmpty) book.author,
      if (book.category.isNotEmpty) book.category,
      if (book.status.isNotEmpty) book.status,
      if (book.words.isNotEmpty) book.words,
    ].join(' · ');
    final intro = book.introduction.replaceAll(RegExp(r'\s+'), '');
    final sourceCount = result.availableSources.length;
    return M3ESurfaceCard(
      padding: const EdgeInsets.all(12),
      radius: M3ERadius.large,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BookCover(
            url: book.cover,
            width: 64,
            height: 88,
            borderRadius: 12,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        book.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.m3eText.titleMediumEmphasized.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    if (sourceCount > 0) ...[
                      const SizedBox(width: 8),
                      M3EBadge(
                        '$sourceCount 个书源',
                        tone: M3EBadgeTone.secondary,
                        tiny: true,
                      ),
                    ],
                  ],
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                if (intro.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    intro,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
