import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/page/source_form_page.dart/source_form_view_model.dart';
import 'package:wick/page/source_form_page.dart/source_login_page.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';
import 'package:wick_engine/legado/login/legado_login_manager.dart';

@RoutePage()
class SourceFormPage extends StatefulWidget {
  final SourceEntity? source;

  const SourceFormPage({super.key, this.source});

  @override
  State<SourceFormPage> createState() => _SourceFormPageState();
}

class _SourceFormPageState extends State<SourceFormPage> {
  final viewModel = GetIt.instance.get<SourceFormViewModel>();
  late final TextEditingController _rawController;

  @override
  void initState() {
    super.initState();
    viewModel.initSignals(widget.source);
    _rawController = TextEditingController(
      text: widget.source?.rawSource ?? '',
    );
  }

  @override
  void dispose() {
    _rawController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: Watch((_) => Text(viewModel.title.value)),
        actions: [
          Watch((_) => _buildLoginButton()),
          IconButton(
            tooltip: '调试',
            onPressed: () => viewModel.navigateSourceFormDebugPage(context),
            icon: const Icon(HugeIcons.strokeRoundedCursorMagicSelection02),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton.filledTonal(
              tooltip: '保存',
              onPressed: () => viewModel.storeSource(),
              icon: const Icon(HugeIcons.strokeRoundedTick02, size: 20),
            ),
          ),
        ],
      ),
      body: Watch(
        (_) {
          final source = viewModel.source.value;
          return SafeArea(
            child: M3EResponsiveContent(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  context.m3eHorizontalPadding,
                  8,
                  context.m3eHorizontalPadding,
                  24,
                ),
                children: [
                  Text(
                    '该书源为阅读 3（Legado）书源，可直接编辑下方 JSON。',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  M3ESegmentedListSection(
                    children: [
                      M3ESegmentedListTile(
                        leading: const M3ESegmentedLead(
                          icon: HugeIcons.strokeRoundedSourceCodeCircle,
                        ),
                        titleText: '启用书源',
                        subtitleText: '关闭后搜索与阅读不会使用该书源',
                        trailing: Switch(
                          value: source.enabled,
                          onChanged: (_) => viewModel.toggleEnabled(),
                        ),
                        onTap: viewModel.toggleEnabled,
                      ),
                      M3ESegmentedListTile(
                        leading: const M3ESegmentedLead(
                          icon: HugeIcons.strokeRoundedCompass,
                        ),
                        titleText: '启用发现',
                        subtitleText: '允许该书源出现在发现页',
                        trailing: Switch(
                          value: source.exploreEnabled,
                          onChanged: (_) => viewModel.toggleExploreEnabled(),
                        ),
                        onTap: viewModel.toggleExploreEnabled,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  M3ESurfaceCard(
                    padding: const EdgeInsets.all(12),
                    child: TextField(
                      controller: _rawController,
                      maxLines: null,
                      minLines: 14,
                      onChanged: viewModel.updateRawSource,
                      style: context.textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        color: colors.onSurface,
                        height: 1.5,
                      ),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        filled: false,
                        hintText: '{\n  "bookSourceName": "示例书源"\n}',
                        errorText: viewModel.rawError.value.isEmpty
                            ? null
                            : viewModel.rawError.value,
                      ),
                    ),
                  ),
                  if (source.id != 0) ...[
                    const SizedBox(height: 16),
                    M3EExpressiveButton(
                      label: '删除书源',
                      icon: HugeIcons.strokeRoundedDelete02,
                      variant: M3EButtonVariant.dangerTonal,
                      expanded: true,
                      onPressed: () => viewModel.destroySource(context),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLoginButton() {
    final source = viewModel.source.value;
    var hasLogin = false;
    try {
      final legadoSource = LegadoSourceEngine.instance.parse(source);
      hasLogin =
          LegadoLoginManager().modeFor(legadoSource) != LegadoLoginMode.none;
    } catch (_) {
      hasLogin = false;
    }
    if (!hasLogin) return const SizedBox.shrink();
    return IconButton(
      tooltip: '登录',
      onPressed: () async {
        await Navigator.of(context).push(
          MaterialPageRoute<bool>(
            builder: (_) => SourceLoginPage(source: source),
          ),
        );
      },
      icon: const Icon(HugeIcons.strokeRoundedLogin03),
    );
  }
}
