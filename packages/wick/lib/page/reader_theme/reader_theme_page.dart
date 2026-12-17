import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart' hide Theme;
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/reader_theme/reader_theme_bottom_sheet.dart';
import 'package:wick/page/reader_theme/reader_theme_view_model.dart';
import 'package:wick/schema/theme.dart';
import 'package:wick/util/dialog_util.dart';
import 'package:wick/util/string_extension.dart';
import 'package:wick/view_model/app_setting_view_model.dart';
import 'package:wick/view_model/app_theme_view_model.dart';

@RoutePage()
class ReaderThemePage extends StatefulWidget {
  const ReaderThemePage({super.key});

  @override
  State<ReaderThemePage> createState() => _ReaderThemePageState();
}

class _ReaderThemePageState extends State<ReaderThemePage> {
  final viewModel = GetIt.instance.get<ReaderThemeViewModel>();
  final settingViewModel = GetIt.instance.get<AppSettingViewModel>();
  final themeViewModel = GetIt.instance.get<AppThemeViewModel>();

  @override
  void initState() {
    super.initState();
    viewModel.initSignal();
    settingViewModel.initSignals();
    themeViewModel.initSignals();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: const Text('阅读器主题'),
      ),
      body: Watch((_) {
        final themes = viewModel.themes.value;
        if (themes.isEmpty) {
          return const M3EEmptyState(
            title: '还没有阅读主题',
            subtitle: '稍后重新进入页面以加载内置主题。',
            icon: HugeIcons.strokeRoundedTextFont,
          );
        }
        final currentTheme = themeViewModel.currentTheme.value;
        final width = MediaQuery.sizeOf(context).width;
        final columns = M3EBreakpoints.of(width) == M3EWindowSize.compact
            ? 2
            : 3;
        return M3EResponsiveContent(
          child: GridView.builder(
            padding: EdgeInsets.fromLTRB(
              context.m3eHorizontalPadding,
              8,
              context.m3eHorizontalPadding,
              24,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              childAspectRatio: 0.74,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: themes.length,
            itemBuilder: (context, index) {
              final theme = themes[index];
              return _ThemeCard(
                theme: theme,
                selected: currentTheme.id == theme.id,
                onDelete: () => viewModel.destroyTheme(theme),
              );
            },
          ),
        );
      }),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  final Theme theme;
  final bool selected;
  final void Function()? onDelete;

  const _ThemeCard({required this.theme, required this.selected, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final background = theme.backgroundColor.toColor() ?? colors.surface;
    return ClipRRect(
      borderRadius: BorderRadius.circular(M3ERadius.large),
      child: M3EInkWell(
        onLongPress: () => handleLongPress(context),
        onTap: () => handleTap(context),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: background),
            if (theme.backgroundImage.isNotEmpty)
              Image.asset(theme.backgroundImage, fit: BoxFit.cover),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    M3EColorTokens.transparent,
                    M3EColorTokens.applyOpacity(
                      M3EColorTokens.coverScrim,
                      0.28,
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(M3ERadius.medium),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: background,
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.outlineVariant),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        theme.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.titleSmall?.copyWith(
                          color: colors.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (selected)
                      Icon(
                        HugeIcons.strokeRoundedTick02,
                        size: 16,
                        color: colors.primary,
                      ),
                  ],
                ),
              ),
            ),
            if (selected)
              Positioned(
                top: 8,
                right: 8,
                child: M3EBadge('使用中', tone: M3EBadgeTone.primary, tiny: true),
              ),
          ],
        ),
      ),
    );
  }

  void handleLongPress(BuildContext context) {
    HapticFeedback.heavyImpact();
    DialogUtil.openBottomSheet(
      ReaderThemeBottomSheet(theme: theme, onDelete: onDelete),
    );
  }

  void handleTap(BuildContext context) async {
    final themeViewModel = GetIt.instance.get<AppThemeViewModel>();
    await themeViewModel.selectTheme(theme);
  }
}
