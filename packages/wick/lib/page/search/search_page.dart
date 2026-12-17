import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/page/search/component/search_result_view.dart';
import 'package:wick/page/search/search_view_model.dart';
import 'package:wick/design/design.dart';

@RoutePage()
class SearchPage extends StatefulWidget {
  final String? credential;
  const SearchPage({super.key, this.credential});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _ClearButton extends StatelessWidget {
  final bool isLoading;
  final void Function()? onTap;
  const _ClearButton({required this.isLoading, this.onTap});

  @override
  Widget build(BuildContext context) {
    var theme = Theme.of(context);
    var colorScheme = theme.colorScheme;
    var icon = Icon(
      HugeIcons.strokeRoundedCancelCircle,
      color: colorScheme.outline,
      size: 20,
    );
    var detector = M3EInkWell(onTap: onTap, child: icon);
    if (!isLoading) return detector;
    var indicator = SizedBox(
      height: 20,
      width: 20,
      child: LoadingIndicator(strokeWidth: 1),
    );
    return Stack(children: [indicator, detector]);
  }
}

class _Input extends StatelessWidget {
  final TextEditingController controller;
  final bool isSearching;
  final void Function()? onClear;
  final void Function(String)? onSubmitted;
  const _Input({
    required this.controller,
    required this.isSearching,
    this.onClear,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    var textField = TextField(
      controller: controller,
      decoration: InputDecoration.collapsed(hintText: '搜索'),
      style: Theme.of(context).textTheme.bodyMedium,
      textInputAction: TextInputAction.search,
      onSubmitted: onSubmitted,
      onTapOutside: (_) => handleTapOutside(context),
    );
    var suffix = ListenableBuilder(listenable: controller, builder: _builder);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final surfaceContainer = colorScheme.surfaceContainer;
    var shapeDecoration = ShapeDecoration(
      shape: StadiumBorder(),
      color: surfaceContainer,
    );
    var container = Container(
      decoration: shapeDecoration,
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(child: textField),
          suffix,
        ],
      ),
    );
    return ListenableBuilder(
      listenable: controller,
      builder: (_, __) => container,
    );
  }

  void handleTap() {
    onClear?.call();
  }

  void handleTapOutside(BuildContext context) {
    FocusScope.of(context).unfocus();
  }

  Widget _builder(BuildContext context, Widget? child) {
    if (controller.text.isEmpty) return const SizedBox();
    return _ClearButton(isLoading: isSearching, onTap: handleTap);
  }
}

class _SearchPageState extends State<SearchPage> {
  final viewModel = GetIt.instance.get<SearchViewModel>();

  @override
  Widget build(BuildContext context) {
    var theme = Theme.of(context);
    var medium = theme.textTheme.bodyMedium;
    var cancel = TextButton(
      onPressed: () => pop(context),
      child: Text('取消', style: medium),
    );
    var input = Watch((context) {
      return _Input(
        controller: viewModel.controller,
        isSearching: viewModel.isSearching.value,
        onClear: () => viewModel.clearController(context),
        onSubmitted: (_) => viewModel.search(context),
      );
    });
    var appBar = AppBar(
      scrolledUnderElevation: 0,
      actions: [cancel],
      centerTitle: false,
      leading: const SizedBox(),
      leadingWidth: 16,
      title: input,
      titleSpacing: 0,
    );
    return PopScope(
      canPop: false,
      child: Scaffold(appBar: appBar, body: Watch(_buildBody)),
    );
  }

  @override
  void dispose() {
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
    viewModel.removeCurrentMaterialBanner(context);
    context.router.maybePop();
  }

  Widget _buildBody(BuildContext context) {
    return SearchResultView(
      results: viewModel.searchedResults.value,
      isSearching: viewModel.isSearching.value,
      onTap: (result) => viewModel.navigateInformationPage(context, result),
    );
  }

  void _listenController() {
    if (viewModel.controller.text.isNotEmpty) return;
    viewModel.clearController(context);
  }
}
