import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/component/reader/reader_turning_mode.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/setting/setting_view_model.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/view_model/source_parser_view_model.dart';

@RoutePage()
class SettingPage extends StatefulWidget {
  const SettingPage({super.key});

  @override
  State<SettingPage> createState() => _SettingPageState();
}

class _SettingPageState extends State<SettingPage> {
  final viewModel = GetIt.instance.get<SettingViewModel>();
  final appearanceViewModel = GetIt.instance.get<SourceParserViewModel>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(scrolledUnderElevation: 0, title: const Text('设置')),
      body: Watch((_) => _buildBody(context)),
    );
  }

  @override
  void initState() {
    super.initState();
    viewModel.initSignals();
  }

  Widget _buildBody(BuildContext context) {
    final colors = context.colorScheme;
    final trailingIcon = Icon(
      HugeIcons.strokeRoundedArrowRight01,
      size: 18,
      color: colors.onSurfaceVariant,
    );
    Widget trailingValue(String value) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: context.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 4),
          trailingIcon,
        ],
      );
    }

    return M3EResponsiveContent(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          const M3ESectionLabel('外观与阅读'),
          M3ESegmentedListSection(
            children: [
              M3ESegmentedListTile(
                leading: const M3ESegmentedLead(
                  icon: HugeIcons.strokeRoundedAiMagic,
                ),
                titleText: '外观与主题',
                subtitleText: '色盘、动效、墨水屏与封面取色',
                trailing: trailingIcon,
                onTap: () => const AppearanceSettingRoute().push(context),
              ),
              M3ESegmentedListTile(
                leading: const M3ESegmentedLead(
                  icon: HugeIcons.strokeRoundedBookOpen02,
                ),
                titleText: '翻页方式',
                subtitleText: '阅读器的翻页动画',
                trailing: trailingValue(_turningModeName()),
                onTap: () => viewModel.openTurningModeBottomSheet(context),
              ),
              if (Platform.isAndroid)
                M3ESegmentedListTile(
                  leading: const M3ESegmentedLead(
                    icon: HugeIcons.strokeRoundedBook02,
                  ),
                  titleText: '墨水屏模式',
                  subtitleText: '减少动画，更适合低刷新率的设备',
                  trailing: Switch(
                    value: appearanceViewModel.eInkEnabled,
                    onChanged: appearanceViewModel.setEInkMode,
                  ),
                ),
            ],
          ),
          const M3ESectionLabel('网络与缓存'),
          M3ESegmentedListSection(
            children: [
              M3ESegmentedListTile(
                leading: const M3ESegmentedLead(
                  icon: HugeIcons.strokeRoundedTimer02,
                ),
                titleText: '请求超时',
                subtitleText: '网络请求最大等待时长，超时将取消请求',
                trailing: trailingValue('${viewModel.timeout.value}秒'),
                onTap: () => viewModel.openTimeoutBottomSheet(context),
              ),
              M3ESegmentedListTile(
                leading: const M3ESegmentedLead(
                  icon: HugeIcons.strokeRoundedCpuSettings,
                ),
                titleText: '最大线程数量',
                subtitleText: '搜索书籍和缓存章节内容时的最大并发请求数',
                trailing: trailingValue('${viewModel.maxConcurrent.value}线程'),
                onTap: () => viewModel.openMaxConcurrentBottomSheet(context),
              ),
              M3ESegmentedListTile(
                leading: const M3ESegmentedLead(
                  icon: HugeIcons.strokeRoundedClock01,
                ),
                titleText: '缓存时长',
                subtitleText: '网络请求缓存的有效时长，不影响封面和章节',
                trailing: trailingValue('${viewModel.cacheDuration.value}小时'),
                onTap: () => viewModel.openCacheDurationBottomSheet(context),
              ),
              M3ESegmentedListTile(
                leading: const M3ESegmentedLead(
                  icon: HugeIcons.strokeRoundedFilter,
                ),
                titleText: '搜索过滤',
                subtitleText: '过滤书名或作者不包含关键字的搜索结果',
                trailing: Switch(
                  value: viewModel.searchFilter.value,
                  onChanged: viewModel.updateSearchFilter,
                ),
              ),
              M3ESegmentedListTile(
                leading: const M3ESegmentedLead(
                  icon: HugeIcons.strokeRoundedClean,
                ),
                titleText: '清理缓存',
                subtitleText: '清除已缓存的网络请求内容',
                trailing: trailingValue(viewModel.cacheSize.value),
                onTap: () => viewModel.openClearCacheDialog(context),
              ),
            ],
          ),
          const M3ESectionLabel('云服务与 AI'),
          M3ESegmentedListSection(
            children: [
              M3ESegmentedListTile(
                leading: const M3ESegmentedLead(
                  icon: HugeIcons.strokeRoundedCloudServer,
                ),
                titleText: '云阅读',
                subtitleText: '服务器地址、账号管理',
                trailing: trailingIcon,
                onTap: () => const CloudReaderSettingRoute().push(context),
              ),
              M3ESegmentedListTile(
                leading: const M3ESegmentedLead(
                  icon: HugeIcons.strokeRoundedAiMagic,
                ),
                titleText: 'AI 设置',
                subtitleText: '配置 AI 服务的接口地址、密钥和模型',
                trailing: trailingIcon,
                onTap: () => const AiSettingRoute().push(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _turningModeName() {
    return switch (viewModel.pageTurnMode.value) {
      PageTurnMode.slide => '滑动翻页',
      PageTurnMode.cover => '覆盖翻页',
      PageTurnMode.curl => '仿真翻页',
      PageTurnMode.none => '无动画',
    };
  }
}
