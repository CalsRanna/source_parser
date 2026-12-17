import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/page/source_page/source_view_model.dart';

@RoutePage()
class SourcePage extends StatefulWidget {
  const SourcePage({super.key});

  @override
  State<SourcePage> createState() => _SourcePageState();
}

class _SourcePageState extends State<SourcePage> {
  final viewModel = GetIt.instance.get<SourceViewModel>();

  @override
  void initState() {
    super.initState();
    viewModel.initSignals();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: const Text('书源管理'),
      ),
      body: Watch((_) {
        final sources = viewModel.sources.value;
        final validating = viewModel.validating.value;
        final total = viewModel.validateTotal.value;
        final done = viewModel.validateDone.value;
        final colors = context.colorScheme;
        return Stack(
          children: [
            M3EResponsiveContent(
              child: CustomScrollView(
                slivers: [
                  if (validating)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          context.m3eHorizontalPadding,
                          8,
                          context.m3eHorizontalPadding,
                          4,
                        ),
                        child: M3ESurfaceCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const M3ELoadingIndicator(size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '正在校验书源',
                                      style: context
                                          .m3eText
                                          .titleSmallEmphasized
                                          .copyWith(color: colors.onSurface),
                                    ),
                                  ),
                                  Text(
                                    '$done / $total',
                                    style: context.textTheme.bodySmall
                                        ?.copyWith(
                                          color: colors.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              M3EWavyProgressIndicator(
                                value: total == 0 ? null : done / total,
                                height: 10,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (sources.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: M3EEmptyState(
                        title: '还没有书源',
                        subtitle: '点击右下角按钮新建书源，或从本地与网络导入 Legado 书源。',
                        icon: HugeIcons.strokeRoundedSourceCodeCircle,
                        action: M3EExpressiveButton(
                          label: '新建书源',
                          icon: HugeIcons.strokeRoundedAdd01,
                          onPressed: () => viewModel.createSource(context),
                        ),
                      ),
                    )
                  else
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.only(
                          top: 8,
                          bottom: MediaQuery.paddingOf(context).bottom + 32,
                        ),
                        child: M3ESegmentedListSection(
                          children: [
                            for (var i = 0; i < sources.length; i++)
                              _SourceTile(
                                key: ValueKey('source-$i'),
                                source: sources[i],
                                index: i,
                                onTap: () => viewModel.editSource(
                                  context,
                                  sources[i],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            M3EFabMenu(
              label: '书源操作',
              items: [
                M3EFabMenuItem(
                  icon: HugeIcons.strokeRoundedAdd01,
                  label: '新建书源',
                  onTap: () => viewModel.createSource(context),
                ),
                M3EFabMenuItem(
                  icon: HugeIcons.strokeRoundedInboxDownload,
                  label: '本地导入',
                  onTap: () => viewModel.importLocalSource(context),
                ),
                M3EFabMenuItem(
                  icon: HugeIcons.strokeRoundedCloudDownload,
                  label: '网络导入',
                  onTap: () => viewModel.importNetworkSource(context),
                ),
                M3EFabMenuItem(
                  icon: HugeIcons.strokeRoundedUpload04,
                  label: '导出书源',
                  onTap: () => viewModel.exportSources(context),
                ),
                M3EFabMenuItem(
                  icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                  label: '批量校验',
                  onTap: () => viewModel.validateSources(context),
                ),
              ],
            ),
          ],
        );
      }),
    );
  }
}

class _SourceTile extends StatelessWidget {
  final SourceEntity source;
  final int index;
  final void Function()? onTap;

  const _SourceTile({
    super.key,
    required this.source,
    required this.index,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final shapes = M3EExpressiveShape.values;
    final shape = shapes[index % shapes.length];
    final enabled = source.enabled;
    return M3ESegmentedListTile(
      leading: M3EShapeAvatar(
        shape: shape,
        size: 40,
        text: source.name.characters.firstOrNull ?? '书',
        backgroundColor: enabled ? colors.primaryContainer : colors.surfaceContainerHighest,
        foregroundColor: enabled ? colors.onPrimaryContainer : colors.onSurfaceVariant,
      ),
      titleText: source.name.isEmpty ? '未命名书源' : source.name,
      subtitleText: source.url.isEmpty ? '未配置地址' : source.url,
      trailing: enabled
          ? Icon(
              HugeIcons.strokeRoundedArrowRight01,
              size: 18,
              color: colors.onSurfaceVariant,
            )
          : const M3EBadge(
              '已停用',
              tone: M3EBadgeTone.neutral,
              tiny: true,
            ),
      onTap: onTap,
    );
  }
}
