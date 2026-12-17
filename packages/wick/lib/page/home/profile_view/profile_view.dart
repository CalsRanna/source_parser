import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/home/bookshelf_view/bookshelf_view_model.dart';
import 'package:wick/page/home/profile_view/profile_dark_mode_switch.dart';
import 'package:wick/page/home/profile_view/profile_setting_list_tile.dart';
import 'package:wick/page/home/profile_view/profile_view_model.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/view_model/source_parser_view_model.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({super.key});

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileHero extends StatelessWidget {
  final int bookCount;
  final int readChapters;
  final double hours;
  final int finished;

  const _ProfileHero({
    required this.bookCount,
    required this.readChapters,
    required this.hours,
    required this.finished,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final stats = [
      _Stat(value: bookCount, unit: '本', label: '在架藏书'),
      _Stat(value: readChapters, unit: '章', label: '已读章节'),
      _Stat(
        value: hours,
        decimals: hours >= 10 ? 0 : 1,
        unit: 'h',
        label: '阅读时长',
      ),
      _Stat(value: finished, unit: '本', label: '已读完'),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 480;
        final content = compact
            ? Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: stats[0]),
                      const SizedBox(width: 16),
                      Expanded(child: stats[1]),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(child: stats[2]),
                      const SizedBox(width: 16),
                      Expanded(child: stats[3]),
                    ],
                  ),
                ],
              )
            : Row(
                children: [
                  for (var i = 0; i < stats.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(child: stats[i]),
                  ],
                ],
              );
        return M3ESurfaceCard(
          color: colors.primaryContainer,
          radius: M3ERadius.extraLarge,
          padding: const EdgeInsets.all(20),
          child: content,
        );
      },
    );
  }
}

class _ProfileViewState extends State<ProfileView> {
  final viewModel = GetIt.instance.get<ProfileViewModel>();
  final bookshelfViewModel = GetIt.instance.get<BookshelfViewModel>();
  final sourceParserViewModel = GetIt.instance.get<SourceParserViewModel>();

  @override
  Widget build(BuildContext context) {
    return Watch((_) {
      final books = bookshelfViewModel.books.value;
      final readChapters = books.fold<int>(
        0,
        (sum, book) => sum + (book.chapterIndex + 1),
      );
      final finished = books.where((book) {
        return book.chapterCount > 0 &&
            book.chapterIndex + 1 >= book.chapterCount;
      }).length;
      final hours = readChapters * 3 / 60;

      return Scaffold(
        appBar: AppBar(
          scrolledUnderElevation: 0,
          titleSpacing: context.m3eHorizontalPadding,
          title: const Text('我的'),
          actions: [
            ProfileDarkModeSwitch(
              darkMode: sourceParserViewModel.isDarkMode.value,
              onModeChanged: sourceParserViewModel.toggleDarkMode,
            ),
            SizedBox(width: context.m3eHorizontalPadding),
          ],
        ),
        body: M3EResponsiveContent(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: context.m3eHorizontalPadding,
                  ),
                  child: M3ESpringEntrance(
                    offsetY: 0.04,
                    child: _ProfileHero(
                      bookCount: books.length,
                      readChapters: readChapters,
                      hours: hours,
                      finished: finished,
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: M3ESectionLabel('阅读配置')),
              SliverToBoxAdapter(
                child: M3ESegmentedListSection(
                  children: [
                    _profileTile(
                      icon: HugeIcons.strokeRoundedSourceCodeCircle,
                      title: '书源管理',
                      subtitle: '管理 Legado 书源与导入规则',
                      onTap: () => const SourceRoute().push(context),
                    ),
                    _profileTile(
                      icon: HugeIcons.strokeRoundedTextFont,
                      title: '阅读器主题',
                      subtitle: '纸张纹理、字号与行距独立配置',
                      onTap: () => const ReaderThemeRoute().push(context),
                    ),
                    _profileTile(
                      icon: HugeIcons.strokeRoundedSmartPhone01,
                      title: '功能布局',
                      subtitle: '自定义 Floating Toolbar 槽位与 FAB',
                      onTap: () => const ReaderLayoutRoute().push(context),
                    ),
                  ],
                ),
              ),
              const SliverToBoxAdapter(child: M3ESectionLabel('扩展与数据')),
              SliverToBoxAdapter(
                child: M3ESegmentedListSection(
                  children: [
                    _profileTile(
                      icon: HugeIcons.strokeRoundedLibrary,
                      title: '云阅读',
                      subtitle: '同步云端书架与阅读进度',
                      onTap: () =>
                          const CloudReaderBookshelfRoute().push(context),
                    ),
                    _profileTile(
                      icon: HugeIcons.strokeRoundedCloudServer,
                      title: '本地服务器',
                      subtitle: '在局域网共享与同步书源',
                      onTap: () => const LocalServerRoute().push(context),
                    ),
                    _profileTile(
                      icon: HugeIcons.strokeRoundedAnalytics01,
                      title: '分析书架',
                      subtitle: '阅读偏好与藏书结构洞察',
                      onTap: () => viewModel.analyze(context),
                    ),
                  ],
                ),
              ),
              const SliverToBoxAdapter(child: M3ESectionLabel('应用')),
              SliverToBoxAdapter(
                child: M3ESegmentedListSection(
                  children: [
                    _profileTile(
                      icon: HugeIcons.strokeRoundedAiMagic,
                      title: '外观与主题',
                      subtitle: '色盘 · 动效 · 墨水屏 · 封面取色',
                      onTap: () => const AppearanceSettingRoute().push(context),
                    ),
                    _profileTile(
                      icon: HugeIcons.strokeRoundedSettings01,
                      title: '设置',
                      subtitle: '翻页方式 · 网络 · 缓存',
                      onTap: () => const SettingRoute().push(context),
                    ),
                    if (viewModel.enableDeveloperMode.value)
                      _profileTile(
                        icon: HugeIcons.strokeRoundedDeveloper,
                        title: '开发者页面',
                        subtitle: '调试工具与数据库预览',
                        onTap: () => viewModel.navigateDeveloperPage(context),
                      ),
                    _profileTile(
                      icon: HugeIcons.strokeRoundedInformationCircle,
                      title: '关于元夕',
                      subtitle: '版本 v1.5.0',
                      onTap: () => viewModel.navigateAboutPage(context),
                    ),
                  ],
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ),
        ),
      );
    });
  }

  @override
  void initState() {
    super.initState();
    viewModel.initSignals();
    if (bookshelfViewModel.books.value.isEmpty) {
      bookshelfViewModel.initSignals();
    }
  }

  Widget _profileTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ProfileSettingListTile(
      icon: icon,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
    );
  }
}

class _Stat extends StatelessWidget {
  final num value;
  final String unit;
  final String label;
  final int decimals;

  const _Stat({
    required this.value,
    required this.unit,
    required this.label,
    this.decimals = 0,
  });

  String _format(num number) {
    return decimals == 0
        ? number.round().toString()
        : number.toStringAsFixed(decimals);
  }

  @override
  Widget build(BuildContext context) {
    final fg = context.colorScheme.onPrimaryContainer;
    final finalText = _format(value);
    return Semantics(
      label: '$label $finalText$unit',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          M3ESpringValue(
            token: M3ESpringToken.slowSpatial,
            value: value.toDouble(),
            from: 0.0,
            builder: (context, t) {
              final shown = t.clamp(0.0, value.toDouble());
              final text = _format(shown);
              return FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: text,
                        style: context.m3eText.displaySmallEmphasized.copyWith(
                          color: fg,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const WidgetSpan(child: SizedBox(width: 2)),
                      TextSpan(
                        text: unit,
                        style: context.m3eText.labelMediumEmphasized.copyWith(
                          color: fg,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: context.m3eText.bodySmallEmphasized.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}
