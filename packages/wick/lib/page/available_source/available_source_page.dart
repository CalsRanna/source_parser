import 'package:auto_route/auto_route.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/model/available_source_entity.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/page/available_source/available_source_view_model.dart';

@RoutePage()
class AvailableSourcePage extends StatefulWidget {
  final List<AvailableSourceEntity>? availableSources;
  final BookEntity book;
  const AvailableSourcePage({
    super.key,
    this.availableSources,
    required this.book,
  });

  @override
  State<AvailableSourcePage> createState() => _AvailableSourcePageState();
}

class _AvailableSourcePageState extends State<AvailableSourcePage> {
  final viewModel = GetIt.instance.get<AvailableSourceViewModel>();

  @override
  Widget build(BuildContext context) {
    var button = IconButton(
      tooltip: '新增',
      onPressed: () => viewModel.navigateAvailableSourceFormPage(context),
      icon: Icon(HugeIcons.strokeRoundedAdd01),
    );
    const text = Text(StringConfig.availableSource);
    return Scaffold(
      appBar: AppBar(scrolledUnderElevation: 0, actions: [button], title: text),
      body: Watch(_buildBody),
    );
  }

  @override
  void initState() {
    super.initState();
    viewModel.initSignals(
      availableSources: widget.availableSources ?? [],
      book: widget.book,
    );
  }

  void switchSource(BuildContext context, int index) async {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: []);
    viewModel.updateAvailableSource(context, index);
  }

  Widget _buildBody(BuildContext context) {
    var listView = ListView.builder(
      itemBuilder: (_, index) => _itemBuilder(index),
      itemCount: viewModel.availableSources.value.length,
      itemExtent: 72,
    );
    return EasyRefresh(
      onRefresh: viewModel.refreshAvailableSources,
      child: listView,
    );
  }

  Widget _buildSubtitle(int index) {
    var theme = Theme.of(context);
    var colorScheme = theme.colorScheme;
    var primary = colorScheme.primary;
    var latestChapter = viewModel.availableSources.value[index].latestChapter;
    if (latestChapter.isEmpty) latestChapter = '未知最新章节';
    final active = viewModel.checkIsActive(index);
    return Text(
      latestChapter,
      style: Theme.of(
        context,
      ).textTheme.bodyMedium?.copyWith(color: active ? primary : null),
    );
  }

  Widget _buildTitle(int index) {
    var theme = Theme.of(context);
    var colorScheme = theme.colorScheme;
    var primary = colorScheme.primary;
    var name = viewModel.availableSources.value[index].name;
    if (name.isEmpty) name = '未知书源';
    final active = viewModel.checkIsActive(index);
    return Text(
      name,
      style: Theme.of(
        context,
      ).textTheme.bodyLarge?.copyWith(color: active ? primary : null),
    );
  }

  Widget _itemBuilder(int index) {
    final active = viewModel.checkIsActive(index);
    return ListTile(
      onLongPress: () => viewModel.openBottomSheet(index),
      onTap: () => switchSource(context, index),
      subtitle: _buildSubtitle(index),
      title: _buildTitle(index),
      trailing: active ? const Icon(HugeIcons.strokeRoundedTick02) : null,
    );
  }
}

// class _AddSourceDialog extends StatelessWidget {
//   const _AddSourceDialog();

//   @override
//   Widget build(BuildContext context) {
//     const children = [
//       LoadingIndicator(),
//       SizedBox(height: 16),
//       Text('正在添加书源'),
//     ];
//     const column = Column(
//       mainAxisAlignment: MainAxisAlignment.center,
//       children: children,
//     );
//     const dialog = Dialog(
//       insetPadding: EdgeInsets.zero,
//       child: column,
//     );
//     return const UnconstrainedBox(
//       child: SizedBox(height: 160, width: 160, child: dialog),
//     );
//   }
// }
