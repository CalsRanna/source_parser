import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/component/information_list_view.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/cloud_search_book_entity.dart';
import 'package:wick/page/cloud_reader/cloud_reader_search_view_model.dart';
import 'package:wick/service/cloud_reader_api_client.dart';
import 'package:wick/util/dialog_util.dart';

@RoutePage()
class CloudReaderBookInfoPage extends StatelessWidget {
  final CloudSearchBookEntity book;

  const CloudReaderBookInfoPage({super.key, required this.book});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final tiles = <Widget>[
      if (book.latestChapterTitle.isNotEmpty)
        M3ESegmentedListTile(
          leading: const M3ESegmentedLead(icon: HugeIcons.strokeRoundedBook02),
          titleText: '最新章节',
          subtitleText: book.latestChapterTitle,
        ),
      if (book.wordCount.isNotEmpty)
        M3ESegmentedListTile(
          leading: const M3ESegmentedLead(
            icon: HugeIcons.strokeRoundedTextFont,
          ),
          titleText: '字数',
          subtitleText: book.wordCount,
        ),
      if (book.originName.isNotEmpty)
        M3ESegmentedListTile(
          leading: const M3ESegmentedLead(icon: HugeIcons.strokeRoundedLink01),
          titleText: '来源',
          subtitleText: book.originName,
        ),
    ];
    return InformationListView(
      name: book.name,
      author: book.author,
      cover: CloudReaderApiClient().getCoverUrl(book.coverUrl),
      category: book.kind,
      introduction: book.intro,
      bottomBar: _buildBottomBar(context),
      children: [
        if (tiles.isNotEmpty)
          M3ESegmentedListSection(padding: EdgeInsets.zero, children: tiles),
        if (tiles.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Icon(
                  HugeIcons.strokeRoundedInformationCircle,
                  size: 16,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '云阅读书籍将从服务器同步章节与进度',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _addToShelf(BuildContext context) async {
    final viewModel = GetIt.instance.get<CloudReaderSearchViewModel>();
    final success = await viewModel.addToShelf(book);
    if (!context.mounted) return;
    if (success) {
      DialogUtil.snackBar('已加入云端书架');
      Navigator.of(context).pop(true);
    } else {
      DialogUtil.snackBar('加入书架失败');
    }
  }

  Widget _buildBottomBar(BuildContext context) {
    return SafeArea(
      top: false,
      child: M3EResponsiveContent(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: M3ESurfaceCard(
            padding: const EdgeInsets.all(8),
            radius: M3ERadius.extraLarge,
            child: M3EExpressiveButton(
              label: '加入云端书架',
              icon: HugeIcons.strokeRoundedAdd01,
              expanded: true,
              large: true,
              onPressed: () => _addToShelf(context),
            ),
          ),
        ),
      ),
    );
  }
}
