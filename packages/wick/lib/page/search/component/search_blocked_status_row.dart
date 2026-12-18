import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/search/search_blocked_source.dart';

/// 搜索页顶部常驻状态行（DESIGN.md §7.8）：展示需要登录或验证的书源数量，
/// 点击后打开底部表单逐个处理，不打断当前搜索结果。
class SearchBlockedStatusRow extends StatelessWidget {
  final List<SearchBlockedSource> items;
  final VoidCallback? onTap;

  const SearchBlockedStatusRow({super.key, required this.items, this.onTap});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final names = items.map((item) => item.name).toList();
    final preview = names.length <= 2
        ? names.join('、')
        : '${names.take(2).join('、')} 等 ${names.length} 个书源';
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: M3ESegmentedListSection(
        padding: EdgeInsets.symmetric(horizontal: context.m3eHorizontalPadding),
        children: [
          M3ESegmentedListTile(
            leading: const M3ESegmentedLead(
              icon: HugeIcons.strokeRoundedShield01,
              selected: true,
            ),
            titleText: '${items.length} 个书源需要登录或验证',
            subtitleText: '$preview · 已暂时跳过',
            trailing: const Icon(HugeIcons.strokeRoundedArrowRight01, size: 16),
            onTap: onTap,
          ),
        ],
      ),
    );
  }
}
