import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/reader_replacement_form_page/reader_replacement_form_view_model.dart';

@RoutePage()
class ReaderReplacementFormPage extends StatefulWidget {
  const ReaderReplacementFormPage({super.key});

  @override
  State<ReaderReplacementFormPage> createState() =>
      _ReaderReplacementFormPageState();
}

class _ReaderReplacementFormPageState extends State<ReaderReplacementFormPage> {
  final viewModel = GetIt.instance.get<ReaderReplacementFormViewModel>();

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton.filledTonal(
              tooltip: '完成',
              onPressed: () => viewModel.complete(context),
              icon: const Icon(HugeIcons.strokeRoundedTick02, size: 20),
            ),
          ),
        ],
        title: const Text('新增替换'),
      ),
      body: SafeArea(
        child: M3EResponsiveContent(
          child: Watch(
            (_) => Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.m3eHorizontalPadding,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  Text(
                    '匹配到的原文会在阅读时自动替换为你设定的内容。',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  M3ESegmentedListSection(
                    padding: EdgeInsets.zero,
                    children: [
                      M3ESegmentedListTile(
                        leading: const M3ESegmentedLead(
                          icon: HugeIcons.strokeRoundedPencilEdit02,
                        ),
                        titleText: '原文',
                        subtitleText: viewModel.from.value.isEmpty
                            ? '输入需要被替换的文字'
                            : viewModel.from.value,
                        trailing: Icon(
                          HugeIcons.strokeRoundedArrowRight01,
                          size: 18,
                          color: colors.onSurfaceVariant,
                        ),
                        onTap: () =>
                            viewModel.navigateReaderReplacementFormInputPage(
                              context,
                              field: 'from',
                            ),
                      ),
                      M3ESegmentedListTile(
                        leading: const M3ESegmentedLead(
                          icon: HugeIcons.strokeRoundedPencilEdit02,
                        ),
                        titleText: '替换后',
                        subtitleText: viewModel.to.value.isEmpty
                            ? '输入替换后的文字'
                            : viewModel.to.value,
                        trailing: Icon(
                          HugeIcons.strokeRoundedArrowRight01,
                          size: 18,
                          color: colors.onSurfaceVariant,
                        ),
                        onTap: () =>
                            viewModel.navigateReaderReplacementFormInputPage(
                              context,
                              field: 'to',
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  M3EExpressiveButton(
                    label: '保存规则',
                    icon: HugeIcons.strokeRoundedTick02,
                    expanded: true,
                    large: true,
                    onPressed: () => viewModel.complete(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
