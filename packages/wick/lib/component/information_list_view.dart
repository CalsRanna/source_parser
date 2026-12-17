import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';
import 'package:wick/widget/book_cover.dart';

class InformationListView extends StatefulWidget {
  final String name;
  final String author;
  final String cover;
  final String? category;
  final String? status;
  final void Function()? onAuthorTap;
  final void Function()? onCoverLongPress;
  final String introduction;
  final List<Widget> children;
  final Widget bottomBar;

  const InformationListView({
    super.key,
    required this.name,
    required this.author,
    required this.cover,
    this.category,
    this.status,
    this.onAuthorTap,
    this.onCoverLongPress,
    required this.introduction,
    this.children = const [],
    required this.bottomBar,
  });

  @override
  State<InformationListView> createState() => _InformationListViewState();
}

class _InformationListViewState extends State<InformationListView> {
  /// Hero 书名区域滚入顶栏下方后顶栏才显示书名，避免与 Hero 大标题重复。
  static const double _titleRevealOffset = 200;

  final ScrollController _scrollController = ScrollController();
  bool _showTitle = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    super.dispose();
  }

  void _handleScroll() {
    final showTitle = _scrollController.offset > _titleRevealOffset;
    if (showTitle != _showTitle) {
      setState(() => _showTitle = showTitle);
    }
  }

  @override
  Widget build(BuildContext context) {
    final horizontal = context.m3eHorizontalPadding;
    final motion = context.m3eMotion;
    return Scaffold(
      bottomNavigationBar: widget.bottomBar,
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverAppBar(
            pinned: true,
            scrolledUnderElevation: 0,
            title: AnimatedOpacity(
              opacity: _showTitle ? 1 : 0,
              duration: motion.fastDuration,
              curve: motion.fastEffectsCurve,
              child: ExcludeSemantics(
                excluding: !_showTitle,
                child: Text(
                  widget.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            actions: [
              if (widget.onCoverLongPress != null)
                IconButton(
                  tooltip: '更换封面',
                  onPressed: widget.onCoverLongPress,
                  icon: const Icon(
                    HugeIcons.strokeRoundedPencilEdit02,
                    size: 20,
                  ),
                ),
            ],
          ),
          SliverToBoxAdapter(
            child: M3EResponsiveContent(
              child: _HeroHeader(
                name: widget.name,
                author: widget.author,
                cover: widget.cover,
                category: widget.category,
                status: widget.status,
                onAuthorTap: widget.onAuthorTap,
                onCoverLongPress: widget.onCoverLongPress,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: M3EResponsiveContent(
              child: Padding(
                padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.introduction.isNotEmpty)
                      _InformationDescription(
                        introduction: widget.introduction,
                      ),
                    for (var i = 0; i < widget.children.length; i++) ...[
                      if (widget.introduction.isNotEmpty || i > 0)
                        const SizedBox(height: 12),
                      widget.children[i],
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

class _HeroHeader extends StatelessWidget {
  final String name;
  final String author;
  final String cover;
  final String? category;
  final String? status;
  final void Function()? onAuthorTap;
  final void Function()? onCoverLongPress;

  const _HeroHeader({
    required this.name,
    required this.author,
    required this.cover,
    this.category,
    this.status,
    this.onAuthorTap,
    this.onCoverLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final white = M3EColorTokens.coverForeground;
    final scrim = M3EColorTokens.coverScrim;
    final tags = <String>[
      if (category != null && category!.isNotEmpty) category!,
      if (status != null && status!.isNotEmpty) status!,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(M3ERadius.extraLarge),
        ),
        child: SizedBox(
          height: 232,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 32, sigmaY: 32),
                child: BookCover(
                  url: cover,
                  width: double.infinity,
                  height: double.infinity,
                  borderRadius: 0,
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      M3EColorTokens.applyOpacity(scrim, 0.5),
                      M3EColorTokens.applyOpacity(scrim, 0.3),
                      M3EColorTokens.applyOpacity(scrim, 0.78),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    M3EInkWell(
                      onLongPress: onCoverLongPress,
                      borderRadius: BorderRadius.circular(M3ERadius.medium),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(M3ERadius.medium),
                          border: Border.all(
                            color: M3EColorTokens.applyOpacity(white, 0.35),
                          ),
                        ),
                        child: BookCover(
                          url: cover,
                          width: 92,
                          height: 128,
                          borderRadius: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (tags.isNotEmpty)
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                for (final tag in tags)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: M3EColorTokens.applyOpacity(
                                        scrim,
                                        0.35,
                                      ),
                                      borderRadius: BorderRadius.circular(9999),
                                      border: Border.all(
                                        color: M3EColorTokens.applyOpacity(
                                          white,
                                          0.25,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      tag,
                                      style: context
                                          .m3eText
                                          .labelSmallEmphasized
                                          .copyWith(color: white),
                                    ),
                                  ),
                              ],
                            ),
                          const SizedBox(height: 8),
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.m3eText.headlineSmallEmphasized
                                .copyWith(color: white),
                          ),
                          if (author.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            M3EInkWell(
                              onTap: onAuthorTap,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        author,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: context.textTheme.bodyMedium
                                            ?.copyWith(
                                              color:
                                                  M3EColorTokens.applyOpacity(
                                                    white,
                                                    0.9,
                                                  ),
                                            ),
                                      ),
                                    ),
                                    if (onAuthorTap != null) ...[
                                      const SizedBox(width: 4),
                                      Icon(
                                        HugeIcons.strokeRoundedArrowRight01,
                                        size: 14,
                                        color: M3EColorTokens.applyOpacity(
                                          white,
                                          0.9,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InformationDescription extends StatefulWidget {
  final String introduction;

  const _InformationDescription({required this.introduction});

  @override
  State<_InformationDescription> createState() =>
      _InformationDescriptionState();
}

class _InformationDescriptionState extends State<_InformationDescription> {
  bool expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    var description = widget.introduction
        .replaceAll(' ', '')
        .replaceAll(RegExp(r' '), '')
        .replaceAll(RegExp(r'\n+'), '\n  ')
        .trim();
    description = '　　$description';
    final isLong = description.length > 120;
    return M3ESurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                HugeIcons.strokeRoundedBookOpen01,
                size: 18,
                color: colors.primary,
              ),
              const SizedBox(width: 8),
              Text(
                '简介',
                style: context.m3eText.labelLargeEmphasized.copyWith(
                  color: colors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            description,
            maxLines: expanded ? null : 5,
            overflow: expanded ? null : TextOverflow.ellipsis,
            style: context.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.7,
            ),
          ),
          if (isLong) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: M3EExpressiveButton(
                label: expanded ? '收起' : '展开',
                variant: M3EButtonVariant.text,
                height: 36,
                trailingIcon: expanded
                    ? HugeIcons.strokeRoundedArrowUp01
                    : HugeIcons.strokeRoundedArrowDown01,
                onPressed: () => setState(() => expanded = !expanded),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
