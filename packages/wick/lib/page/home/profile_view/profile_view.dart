import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/home/bookshelf_view/bookshelf_view_model.dart';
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
    return M3ESurfaceCard(
      color: colors.primaryContainer,
      radius: M3ERadius.extraLarge,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: _Stat(value: '$bookCount', unit: '本', label: '在架藏书'),
          ),
          Expanded(
            child: _Stat(value: '$readChapters', unit: '章', label: '已读章节'),
          ),
          Expanded(
            child: _Stat(
              value: hours >= 10
                  ? hours.toStringAsFixed(0)
                  : hours.toStringAsFixed(1),
              unit: 'h',
              label: '阅读时长',
            ),
          ),
          Expanded(
            child: _Stat(value: '$finished', unit: '本', label: '已读完'),
          ),
        ],
      ),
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

      return SafeArea(
        bottom: false,
        child: M3EResponsiveContent(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: M3EBigHeader(
                  eyebrow: '凤箫声动 · 玉壶光转',
                  title: '我的',
                  actions: [
                    IconButton.filledTonal(
                      tooltip: '切换深浅色',
                      onPressed: sourceParserViewModel.toggleDarkMode,
                      icon: Icon(
                        sourceParserViewModel.isDarkMode.value
                            ? HugeIcons.strokeRoundedSun03
                            : HugeIcons.strokeRoundedMoon02,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: context.m3eHorizontalPadding,
                  ),
                  child: _ProfileHero(
                    bookCount: books.length,
                    readChapters: readChapters,
                    hours: hours,
                    finished: finished,
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: M3ESectionLabel('阅读配置')),
              SliverToBoxAdapter(
                child: M3ESegmentedListSection(
                  children: [
                    _profileTile(
                      context,
                      icon: HugeIcons.strokeRoundedSourceCodeCircle,
                      title: '书源管理',
                      subtitle: '管理 Legado 书源与导入规则',
                      onTap: () => const SourceRoute().push(context),
                    ),
                    _profileTile(
                      context,
                      icon: HugeIcons.strokeRoundedTextFont,
                      title: '阅读器主题',
                      subtitle: '纸张纹理、字号与行距独立配置',
                      onTap: () => const ReaderThemeRoute().push(context),
                    ),
                    _profileTile(
                      context,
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
                      context,
                      icon: HugeIcons.strokeRoundedLibrary,
                      title: '云阅读',
                      subtitle: '共享同一套书架、弹层与波浪进度',
                      onTap: () =>
                          const CloudReaderBookshelfRoute().push(context),
                    ),
                    _profileTile(
                      context,
                      icon: HugeIcons.strokeRoundedCloudServer,
                      title: '本地服务器',
                      subtitle: '在局域网共享与同步书源',
                      onTap: () => const LocalServerRoute().push(context),
                    ),
                    _profileTile(
                      context,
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
                      context,
                      icon: HugeIcons.strokeRoundedAiMagic,
                      title: '外观与主题',
                      subtitle: '色盘 · 动效 · 墨水屏 · 封面取色',
                      onTap: () => const AppearanceSettingRoute().push(context),
                    ),
                    _profileTile(
                      context,
                      icon: HugeIcons.strokeRoundedSettings01,
                      title: '设置',
                      subtitle: '翻页方式 · 网络 · 缓存',
                      onTap: () => const SettingRoute().push(context),
                    ),
                    if (viewModel.enableDeveloperMode.value)
                      _profileTile(
                        context,
                        icon: HugeIcons.strokeRoundedDeveloper,
                        title: '开发者页面',
                        subtitle: '调试工具与数据库预览',
                        onTap: () => viewModel.navigateDeveloperPage(context),
                      ),
                    _profileTile(
                      context,
                      icon: HugeIcons.strokeRoundedInformationCircle,
                      title: '关于元夕',
                      subtitle: 'v1.5.0 · 凤箫声动，玉壶光转',
                      onTap: () => viewModel.navigateAboutPage(context),
                    ),
                  ],
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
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

  Widget _profileTile(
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

class _Stat extends StatelessWidget {
  final String value;
  final String unit;
  final String label;

  const _Stat({required this.value, required this.unit, required this.label});

  @override
  Widget build(BuildContext context) {
    final fg = context.colorScheme.onPrimaryContainer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: value,
                style: context.m3eText.headlineSmallEmphasized.copyWith(
                  color: fg,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              TextSpan(
                text: unit,
                style: context.textTheme.bodySmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        Text(
          label,
          style: context.textTheme.bodySmall?.copyWith(
            color: fg,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
