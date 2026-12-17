import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../foundation/m3e_context_ext.dart';
import 'm3e_expressive_button.dart';

/// 标准胶囊搜索栏头部（DESIGN.md §7.2）。
class M3ESearchHeader extends StatelessWidget {
  final TextEditingController controller;
  final bool isSearching;
  final VoidCallback onSearch;
  final VoidCallback? onStop;
  final VoidCallback? onBack;
  final String hintText;
  final bool autofocus;
  final bool showBack;

  const M3ESearchHeader({
    super.key,
    required this.controller,
    required this.isSearching,
    required this.onSearch,
    this.onStop,
    this.onBack,
    this.hintText = '搜索书名、作者或分类',
    this.autofocus = false,
    this.showBack = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final searchBar = SearchBar(
      controller: controller,
      autoFocus: autofocus,
      hintText: hintText,
      elevation: const WidgetStatePropertyAll(0),
      constraints: const BoxConstraints(minHeight: 56, maxHeight: 56),
      leading: Icon(
        HugeIcons.strokeRoundedSearch01,
        size: 20,
        color: colors.onSurfaceVariant,
      ),
      trailing: [
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            if (value.text.isEmpty) return const SizedBox.shrink();
            return IconButton(
              tooltip: '清除',
              onPressed: controller.clear,
              icon: Icon(
                HugeIcons.strokeRoundedCancel01,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
            );
          },
        ),
      ],
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => onSearch(),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 12, 8),
      child: Row(
        children: [
          if (showBack)
            IconButton(
              tooltip: '返回',
              onPressed: onBack ?? () => Navigator.of(context).maybePop(),
              icon: const Icon(HugeIcons.strokeRoundedArrowLeft01, size: 24),
            ),
          Expanded(child: searchBar),
          const SizedBox(width: 8),
          M3EExpressiveButton(
            label: isSearching ? '停止' : '搜索',
            height: 48,
            variant: isSearching
                ? M3EButtonVariant.tonal
                : M3EButtonVariant.filled,
            onPressed: isSearching ? (onStop ?? onSearch) : onSearch,
          ),
        ],
      ),
    );
  }
}

/// 一级页面大标题头（eyebrow + headlineMediumEmphasized + 可选操作区）。
class M3EBigHeader extends StatelessWidget {
  final String title;
  final String? eyebrow;
  final List<Widget> actions;

  const M3EBigHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        context.m3eHorizontalPadding,
        4,
        context.m3eHorizontalPadding,
        12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null && eyebrow!.isNotEmpty) ...[
                  Text(
                    eyebrow!,
                    style: context.m3eText.labelSmallEmphasized.copyWith(
                      color: colors.primary,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  title,
                  style: context.m3eText.headlineMediumEmphasized.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              ],
            ),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(width: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < actions.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  actions[i],
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
