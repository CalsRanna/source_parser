import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/page/reader_replacement/reader_replacement_view_model.dart';

@RoutePage()
class ReaderReplacementPage extends StatefulWidget {
  final BookEntity book;
  const ReaderReplacementPage({super.key, required this.book});

  @override
  State<ReaderReplacementPage> createState() => _ReaderReplacementPageState();
}

class _ReaderReplacementPageState extends State<ReaderReplacementPage> {
  final viewModel = GetIt.instance.get<ReaderReplacementViewModel>();

  @override
  void initState() {
    super.initState();
    viewModel.initSignals(widget.book.id);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: const Text('替换规则'),
      ),
      body: Watch((_) {
        final replacements = viewModel.replacements.value;
        if (replacements.isEmpty) {
          return M3EEmptyState(
            title: '还没有替换规则',
            subtitle: '添加原文与替换词，阅读时会自动修正对应文本。',
            icon: HugeIcons.strokeRoundedSearchReplace,
            action: M3EExpressiveButton(
              label: '新增规则',
              icon: HugeIcons.strokeRoundedAdd01,
              onPressed: () => viewModel.addReplacement(context, widget.book.id),
            ),
          );
        }
        return M3EResponsiveContent(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              0,
              8,
              0,
              MediaQuery.paddingOf(context).bottom + 32,
            ),
            children: [
              M3ESegmentedListSection(
                children: [
                  for (var i = 0; i < replacements.length; i++)
                    M3ESegmentedListTile(
                      leading: const M3ESegmentedLead(
                        icon: HugeIcons.strokeRoundedSearchReplace,
                      ),
                      titleText:
                          '${replacements[i].source}  →  ${replacements[i].target}',
                      subtitleText: '轻触或长按管理规则',
                      trailing: Icon(
                        HugeIcons.strokeRoundedArrowRight01,
                        size: 18,
                        color: colors.onSurfaceVariant,
                      ),
                      onTap: () => viewModel.openBottomSheet(context, i),
                      onLongPress: () => viewModel.openBottomSheet(context, i),
                    ),
                ],
              ),
            ],
          ),
        );
      }),
      floatingActionButton: FloatingActionButton(
        tooltip: '新增替换规则',
        onPressed: () => viewModel.addReplacement(context, widget.book.id),
        child: const Icon(HugeIcons.strokeRoundedAdd01),
      ),
    );
  }
}
