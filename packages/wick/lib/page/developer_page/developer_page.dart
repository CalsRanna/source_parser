import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/developer_page/developer_view_model.dart';

@RoutePage()
class DeveloperPage extends StatefulWidget {
  const DeveloperPage({super.key});

  @override
  State<DeveloperPage> createState() => _DeveloperPageState();
}

class _DeveloperPageState extends State<DeveloperPage> {
  final viewModel = GetIt.instance.get<DeveloperViewModel>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: const Text('开发者页面'),
      ),
      body: M3EResponsiveContent(
        child: ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 24),
          children: [
            M3ESegmentedListSection(
              children: [
                M3ESegmentedListTile(
                  leading: const M3ESegmentedLead(
                    icon: HugeIcons.strokeRoundedBug01,
                  ),
                  titleText: '启用开发者模式',
                  subtitleText: '关闭后将从「我的」页面隐藏入口',
                  trailing: Switch(
                    value: true,
                    onChanged: (_) => viewModel.disableDeveloperMode(context),
                  ),
                  onTap: () => viewModel.disableDeveloperMode(context),
                ),
              ],
            ),
            const M3ESectionLabel('工具'),
            M3ESegmentedListSection(
              children: [
                _tile(
                  context,
                  icon: HugeIcons.strokeRoundedFolderFileStorage,
                  title: '文件管理',
                  subtitle: '浏览并管理应用沙盒文件',
                  onTap: () => viewModel.navigateFileManagerPage(context),
                ),
                _tile(
                  context,
                  icon: HugeIcons.strokeRoundedDatabase,
                  title: '本地数据库',
                  subtitle: '预览 Laconic 数据库表与记录',
                  onTap: () => viewModel.navigateDatabasePage(context),
                ),
                _tile(
                  context,
                  icon: HugeIcons.strokeRoundedDatabaseSetting,
                  title: '清理数据库',
                  subtitle: '删除 id 为 0 的残留记录',
                  onTap: () => viewModel.cleanDatabase(context),
                ),
                _tile(
                  context,
                  icon: HugeIcons.strokeRoundedColors,
                  title: '颜色选择器',
                  subtitle: '调试主题取色与颜色输入',
                  onTap: () => viewModel.navigateColor(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return M3ESegmentedListTile(
      leading: M3ESegmentedLead(icon: icon),
      titleText: title,
      subtitleText: subtitle,
      trailing: Icon(
        HugeIcons.strokeRoundedArrowRight01,
        size: 18,
        color: context.colorScheme.onSurfaceVariant,
      ),
      onTap: onTap,
    );
  }
}
