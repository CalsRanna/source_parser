import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/book_entity.dart';

class InformationBottomView extends StatelessWidget {
  final BookEntity book;
  final bool isInShelf;
  final void Function()? onIsInShelfChanged;
  final void Function()? onReaderOpened;

  const InformationBottomView({
    super.key,
    required this.book,
    required this.isInShelf,
    this.onIsInShelfChanged,
    this.onReaderOpened,
  });

  @override
  Widget build(BuildContext context) {
    final hasProgress = book.pageIndex != 0 || book.chapterIndex != 0;
    return SafeArea(
      top: false,
      child: M3EResponsiveContent(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: M3ESurfaceCard(
            padding: const EdgeInsets.all(8),
            radius: M3ERadius.extraLarge,
            child: Row(
              children: [
                M3EExpressiveButton(
                  label: isInShelf ? '已在书架' : '加入书架',
                  icon: isInShelf
                      ? HugeIcons.strokeRoundedTick02
                      : HugeIcons.strokeRoundedLibrary,
                  variant: isInShelf
                      ? M3EButtonVariant.outlined
                      : M3EButtonVariant.tonal,
                  large: true,
                  onPressed: onIsInShelfChanged,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: M3EExpressiveButton(
                    label: hasProgress ? '继续阅读' : '立即阅读',
                    icon: HugeIcons.strokeRoundedBookOpen02,
                    expanded: true,
                    large: true,
                    onPressed: onReaderOpened,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
