import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/search/search_blocked_source.dart';
import 'package:wick_engine/legado/interaction/legado_interaction_scope.dart';

/// M3E ModalBottomSheet：列出搜索时被拦截、需要用户登录或验证的书源。
///
/// 点击条目进入该书的登录/验证流程；处理完成后由上层重新搜索该书源。
class SearchBlockedSourcesSheet extends StatelessWidget {
  final List<SearchBlockedSource> items;
  final Future<void> Function(SearchBlockedSource item)? onResolve;

  const SearchBlockedSourcesSheet({
    super.key,
    required this.items,
    this.onResolve,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '需要登录或验证的书源',
                    style: context.m3eText.titleLargeEmphasized.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '这些书源在搜索时要求登录或网页验证，已暂时跳过。处理后会重新搜索该书源。',
                    style: context.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                child: M3ESegmentedListSection(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final item in items)
                      M3ESegmentedListTile(
                        leading: M3ESegmentedLead(
                          icon: _iconFor(item.kind),
                          selected: true,
                        ),
                        title: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.m3eText.titleMediumEmphasized
                              .copyWith(color: colors.onSurface),
                        ),
                        subtitleText: item.kindLabel,
                        trailing: const Icon(
                          HugeIcons.strokeRoundedArrowRight01,
                          size: 16,
                        ),
                        onTap: () => _resolve(context, item),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconFor(LegadoInteractionKind kind) {
    return switch (kind) {
      LegadoInteractionKind.login => HugeIcons.strokeRoundedLogin03,
      LegadoInteractionKind.captcha => HugeIcons.strokeRoundedSecurityCheck,
      LegadoInteractionKind.browser => HugeIcons.strokeRoundedShield01,
    };
  }

  Future<void> _resolve(BuildContext context, SearchBlockedSource item) async {
    Navigator.of(context).pop();
    await onResolve?.call(item);
  }
}
