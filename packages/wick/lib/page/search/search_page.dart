import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/search/component/search_blocked_sources_sheet.dart';
import 'package:wick/page/search/component/search_blocked_status_row.dart';
import 'package:wick/page/search/component/search_result_view.dart';
import 'package:wick/page/search/search_blocked_source.dart';
import 'package:wick/page/search/search_view_model.dart';
import 'package:wick/page/source_form_page.dart/source_login_page.dart';
import 'package:wick_engine/legado/interaction/legado_interaction_scope.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';
import 'package:wick_engine/legado/login/legado_login_manager.dart';

@RoutePage()
class SearchPage extends StatefulWidget {
  final String? credential;
  const SearchPage({super.key, this.credential});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final viewModel = GetIt.instance.get<SearchViewModel>();

  @override
  Widget build(BuildContext context) {
    final header = Watch(
      (context) => M3ESearchHeader(
        controller: viewModel.controller,
        isSearching: viewModel.isSearching.value,
        onSearch: viewModel.search,
        onStop: viewModel.stopSearch,
        onBack: () => pop(context),
        hintText: '搜索书名、作者或分类',
        autofocus: widget.credential == null,
      ),
    );
    final progress = Watch(
      (_) => viewModel.isSearching.value
          ? const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: M3EWavyProgressIndicator(height: 4),
            )
          : const SizedBox.shrink(),
    );
    final blockedRow = Watch(
      (_) => SearchBlockedStatusRow(
        items: viewModel.blockedSources.value,
        onTap: () => _openBlockedSheet(context),
      ),
    );
    final body = Watch(
      (_) => SearchResultView(
        results: viewModel.searchedResults.value,
        isSearching: viewModel.isSearching.value,
        onTap: (result) => viewModel.navigateInformationPage(context, result),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: M3EResponsiveContent(
          child: Column(
            children: [
              header,
              progress,
              blockedRow,
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    viewModel.controller.removeListener(_listenController);
    viewModel.stopSearch();
    viewModel.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    viewModel.initSignals();
    viewModel.controller.text = widget.credential ?? '';
    viewModel.controller.addListener(_listenController);
  }

  void pop(BuildContext context) {
    viewModel.stopSearch();
    context.router.maybePop();
  }

  void _listenController() {
    if (viewModel.controller.text.isNotEmpty) return;
    viewModel.clearController();
  }

  void _openBlockedSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => Watch(
        (_) => SearchBlockedSourcesSheet(
          items: viewModel.blockedSources.value,
          onResolve: (item) => _resolveBlockedSource(context, item),
        ),
      ),
    );
  }

  Future<void> _resolveBlockedSource(
    BuildContext context,
    SearchBlockedSource item,
  ) async {
    final engine = LegadoSourceEngine.instance;
    final legadoSource = engine.parse(item.source);
    final loginManager = LegadoLoginManager(engine);
    switch (item.kind) {
      case LegadoInteractionKind.login:
        if (loginManager.modeFor(legadoSource) == LegadoLoginMode.none) {
          return;
        }
        final ok = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => SourceLoginPage(source: item.source),
          ),
        );
        if (!mounted || ok != true) return;
        await viewModel.retryBlockedSource(item);
      case LegadoInteractionKind.captcha:
      case LegadoInteractionKind.browser:
        // 单源交互式重试：由引擎按书源脚本的实际时机调起验证码弹窗或
        // 交互式 WebView，用户完成后继续本次搜索。
        await viewModel.retryBlockedSource(item, interactive: true);
    }
  }
}
