import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';
import 'package:wick_engine/legado/login/legado_login_manager.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/page/source_form_page.dart/source_form_view_model.dart';
import 'package:wick/page/source_form_page.dart/source_login_page.dart';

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
  Widget build(BuildContext context) {
    final appBar = AppBar(
      scrolledUnderElevation: 0,
      actions: [
        Watch((_) => _buildLoginButton()),
        _buildDebugButton(),
        _buildStoreButton(),
      ],
      centerTitle: true,
      title: Watch((_) => Text(viewModel.title.value)),
    );
    return Scaffold(
      appBar: appBar,
      body: Watch(
        (_) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '该书源为阅读3（Legado）书源，直接编辑以下 JSON。',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _rawController,
              maxLines: null,
              minLines: 12,
              onChanged: viewModel.updateRawSource,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                errorText: viewModel.rawError.value.isEmpty
                    ? null
                    : viewModel.rawError.value,
              ),
            ),
            const SizedBox(height: 16),
            _buildDestroyButton(),
          ],
        ),
      ),
    );
  }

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

  Widget _buildDebugButton() {
    return IconButton(
      tooltip: '调试',
      onPressed: () => viewModel.navigateSourceFormDebugPage(context),
      icon: const Icon(HugeIcons.strokeRoundedCursorMagicSelection02),
    );
  }

  Widget _buildDestroyButton() {
    if (viewModel.source.value.id == 0) return const SizedBox();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final error = colorScheme.error;
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: ElevatedButton(
        onPressed: () => viewModel.destroySource(context),
        child: Text(
          '删除',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: error),
        ),
      ),
    );
  }

  Widget _buildLoginButton() {
    final source = viewModel.source.value;
    bool hasLogin = false;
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

  Widget _buildStoreButton() {
    return IconButton(
      tooltip: '保存',
      onPressed: () => viewModel.storeSource(),
      icon: const Icon(HugeIcons.strokeRoundedTick02),
    );
  }
}
