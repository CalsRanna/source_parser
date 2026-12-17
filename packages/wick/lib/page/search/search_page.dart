import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/search/component/search_result_view.dart';
import 'package:wick/page/search/search_view_model.dart';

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
  void initState() {
    super.initState();
    viewModel.initSignals();
    viewModel.controller.text = widget.credential ?? '';
    viewModel.controller.addListener(_listenController);
  }

  @override
  void dispose() {
    viewModel.controller.removeListener(_listenController);
    viewModel.stopSearch();
    viewModel.dispose();
    super.dispose();
  }

  void _listenController() {
    if (viewModel.controller.text.isNotEmpty) return;
    viewModel.clearController(context);
  }

  void pop(BuildContext context) {
    viewModel.stopSearch();
    viewModel.removeCurrentMaterialBanner(context);
    context.router.maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final header = Watch(
      (context) => M3ESearchHeader(
        controller: viewModel.controller,
        isSearching: viewModel.isSearching.value,
        onSearch: () => viewModel.search(context),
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
    final body = Watch(
      (_) => SearchResultView(
        results: viewModel.searchedResults.value,
        isSearching: viewModel.isSearching.value,
        onTap: (result) =>
            viewModel.navigateInformationPage(context, result),
      ),
    );
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: M3EResponsiveContent(
            child: Column(
              children: [
                header,
                progress,
                Expanded(child: body),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
