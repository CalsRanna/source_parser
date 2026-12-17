import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/util/color_extension.dart';
import 'package:wick/view_model/source_parser_view_model.dart';

@RoutePage()
class AppearanceSettingPage extends StatefulWidget {
  const AppearanceSettingPage({super.key});

  @override
  State<AppearanceSettingPage> createState() => _AppearanceSettingPageState();
}

class _AppearanceSettingPageState extends State<AppearanceSettingPage> {
  final viewModel = GetIt.instance.get<SourceParserViewModel>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(scrolledUnderElevation: 0, title: const Text('外观与主题')),
      body: Watch((_) {
        final config = viewModel.config;
        final colors = context.colorScheme;
        final seedHex = config.seedColor
            .toHex()
            ?.replaceFirst('#FF', '#')
            .toUpperCase();
        return ListView(
          padding: EdgeInsets.only(bottom: 24),
          children: [
            const M3ESectionLabel(
              '实时预览',
              padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
            ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.m3eHorizontalPadding,
              ),
              child: _PreviewCard(config: config),
            ),
            const M3ESectionLabel('明暗模式'),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.m3eHorizontalPadding,
              ),
              child: M3EButtonGroup<ThemeMode>(
                expanded: true,
                selected: config.themeMode,
                onChanged: viewModel.setThemeMode,
                items: const [
                  M3EButtonGroupItem(
                    value: ThemeMode.system,
                    label: '跟随系统',
                    icon: HugeIcons.strokeRoundedComputerSettings,
                  ),
                  M3EButtonGroupItem(
                    value: ThemeMode.light,
                    label: '浅色',
                    icon: HugeIcons.strokeRoundedSun03,
                  ),
                  M3EButtonGroupItem(
                    value: ThemeMode.dark,
                    label: '深色',
                    icon: HugeIcons.strokeRoundedMoon02,
                  ),
                ],
              ),
            ),
            M3ESectionLabel(
              '品牌色盘 · ${config.eInkMode ? '墨水屏下为单色' : (seedHex ?? '')}',
            ),
            _PaletteGrid(viewModel: viewModel, config: config),
            const M3ESectionLabel('色彩表现风格'),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.m3eHorizontalPadding,
              ),
              child: M3EButtonGroup<DynamicSchemeVariant>(
                expanded: true,
                selected: config.schemeVariant,
                onChanged: viewModel.setSchemeVariant,
                items: const [
                  M3EButtonGroupItem(
                    value: DynamicSchemeVariant.expressive,
                    label: 'Expressive',
                  ),
                  M3EButtonGroupItem(
                    value: DynamicSchemeVariant.vibrant,
                    label: 'Vibrant',
                  ),
                  M3EButtonGroupItem(
                    value: DynamicSchemeVariant.tonalSpot,
                    label: 'TonalSpot',
                  ),
                ],
              ),
            ),
            const M3ESectionLabel('动效物理方案'),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.m3eHorizontalPadding,
              ),
              child: M3EButtonGroup<M3EMotionScheme>(
                expanded: true,
                selected: config.motionScheme,
                onChanged: viewModel.setMotionScheme,
                items: const [
                  M3EButtonGroupItem(
                    value: M3EMotionScheme.expressive,
                    label: 'Expressive · 弹性回弹',
                  ),
                  M3EButtonGroupItem(
                    value: M3EMotionScheme.standard,
                    label: 'Standard · 克制平滑',
                  ),
                ],
              ),
            ),
            const M3ESectionLabel('细节开关'),
            M3ESegmentedListSection(
              children: [
                M3ESegmentedListTile(
                  leading: const M3ESegmentedLead(
                    icon: HugeIcons.strokeRoundedAiMagic,
                  ),
                  titleText: '封面局部动态取色',
                  subtitleText: '详情页依据封面主色生成局部 ColorScheme',
                  trailing: Switch(
                    value: config.coverDynamicColor,
                    onChanged: viewModel.setCoverDynamicColor,
                  ),
                ),
                M3ESegmentedListTile(
                  leading: const M3ESegmentedLead(
                    icon: HugeIcons.strokeRoundedColors,
                  ),
                  titleText: '系统动态取色',
                  subtitleText: 'Android 12+ 读取壁纸色板，桌面端读取系统强调色',
                  trailing: Switch(
                    value: config.useDynamicColor,
                    onChanged: viewModel.setUseDynamicColor,
                  ),
                ),
                M3ESegmentedListTile(
                  leading: const M3ESegmentedLead(
                    icon: HugeIcons.strokeRoundedBookOpen02,
                  ),
                  titleText: '墨水屏模式（E-Ink）',
                  subtitleText: '单色高对比 · 零动效 · 无水波纹 · 描边分界',
                  trailing: Switch(
                    value: config.eInkMode,
                    onChanged: viewModel.setEInkMode,
                  ),
                ),
              ],
            ),
            const M3ESectionLabel('阅读器悬浮工具栏配色'),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.m3eHorizontalPadding,
              ),
              child: M3EButtonGroup<bool>(
                expanded: true,
                selected: config.readerToolbarVibrant,
                onChanged: viewModel.setReaderToolbarVibrant,
                items: const [
                  M3EButtonGroupItem(value: false, label: 'Standard · 沉静'),
                  M3EButtonGroupItem(value: true, label: 'Vibrant · 高表现'),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              child: Text(
                '阅读正文画布由 AppThemeViewModel 独立管理，外壳的色盘、明暗、墨水屏不会改变正文背景与排版。',
                style: context.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _HsvSlider extends StatelessWidget {
  final String label;
  final double value;
  final double max;
  final ValueChanged<double> onChanged;

  const _HsvSlider({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 56,
          child: Text(label, style: context.textTheme.bodySmall),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(0, max),
            max: max,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

class _PaletteGrid extends StatelessWidget {
  final SourceParserViewModel viewModel;
  final AppThemeConfig config;

  const _PaletteGrid({required this.viewModel, required this.config});

  @override
  Widget build(BuildContext context) {
    final selectedSeed = config.seedColor.toARGB32();
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.m3eHorizontalPadding),
      child: GridView.count(
        crossAxisCount: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 8,
        childAspectRatio: 0.92,
        children: [
          for (final palette in m3ePalettes)
            _Swatch(
              label: palette.name,
              color: palette.seedColor,
              selected: palette.seedColor.toARGB32() == selectedSeed,
              onTap: () {
                viewModel.setColorSeed(palette.seedColor);
                viewModel.setSchemeVariant(palette.variant);
              },
            ),
          _Swatch(
            label: '自定义',
            color: config.seedColor,
            selected: m3ePalettes.every(
              (p) => p.seedColor.toARGB32() != selectedSeed,
            ),
            custom: true,
            onTap: () => _pickCustomColor(context),
          ),
        ],
      ),
    );
  }

  Future<void> _pickCustomColor(BuildContext context) async {
    var seed = config.seedColor;
    final picked = await showDialog<Color>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            final hsv = HSVColor.fromColor(seed);
            final colors = Theme.of(context).colorScheme;
            return AlertDialog(
              title: const Text('自定义种子色'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 56,
                    decoration: BoxDecoration(
                      color: seed,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colors.outlineVariant),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    seed.toHex() ?? '',
                    style: context.textTheme.labelMedium,
                  ),
                  const SizedBox(height: 8),
                  _HsvSlider(
                    label: '色相',
                    value: hsv.hue,
                    max: 360,
                    onChanged: (v) => setState(() {
                      seed = hsv.withHue(v).toColor();
                    }),
                  ),
                  _HsvSlider(
                    label: '饱和度',
                    value: hsv.saturation,
                    max: 1,
                    onChanged: (v) => setState(() {
                      seed = hsv.withSaturation(v).toColor();
                    }),
                  ),
                  _HsvSlider(
                    label: '明度',
                    value: hsv.value,
                    max: 1,
                    onChanged: (v) => setState(() {
                      seed = hsv.withValue(v).toColor();
                    }),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(seed),
                  child: const Text('确定'),
                ),
              ],
            );
          },
        );
      },
    );
    if (picked == null) return;
    viewModel.setColorSeed(picked);
  }
}

class _PreviewCard extends StatelessWidget {
  final AppThemeConfig config;

  const _PreviewCard({required this.config});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final palette = m3ePalettes.firstWhere(
      (p) => p.seedColor.toARGB32() == config.seedColor.toARGB32(),
      orElse: () => m3ePalettes.first,
    );
    return M3ESurfaceCard(
      radius: M3ERadius.largeIncreased,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          M3ESurfaceCard(
            color: colors.surfaceContainerHigh,
            radius: M3ERadius.large,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const M3EShapeAvatar(
                  text: '元',
                  shape: M3EExpressiveShape.burst,
                  size: 34,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        palette.name,
                        style: context.m3eText.titleMediumEmphasized.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                      Text(
                        '${config.schemeVariant.name} · ${config.motionScheme.name}',
                        style: context.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const M3EBadge('实时生效', tone: M3EBadgeTone.secondary),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: M3EExpressiveButton(label: '立即阅读', onPressed: () {}),
              ),
              const SizedBox(width: 8),
              M3EExpressiveButton(
                label: '加入书架',
                variant: M3EButtonVariant.tonal,
                onPressed: () {},
              ),
              const SizedBox(width: 8),
              const M3EShapeAvatar(
                shape: M3EExpressiveShape.cookie,
                icon: HugeIcons.strokeRoundedMoreVertical,
                size: 44,
              ),
            ],
          ),
          const SizedBox(height: 12),
          const M3EWavyProgressIndicator(value: 0.64),
          const SizedBox(height: 8),
          Row(
            children: [
              const M3ELoadingIndicator(size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '加载中…',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              M3EButtonGroup<ThemeMode>(
                compact: true,
                height: 36,
                selected: ThemeMode.system,
                onChanged: _noop,
                items: const [
                  M3EButtonGroupItem(value: ThemeMode.system, label: '列表'),
                  M3EButtonGroupItem(value: ThemeMode.light, label: '网格'),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  static void _noop(ThemeMode _) {}
}

class _Swatch extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final bool custom;
  final VoidCallback onTap;

  const _Swatch({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
    this.custom = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    return M3EInkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? colors.primary : Colors.transparent,
                width: 2.5,
              ),
            ),
            child: M3EShapeAvatar(
              shape: custom
                  ? M3EExpressiveShape.sunny
                  : (selected
                        ? M3EExpressiveShape.cookie
                        : M3EExpressiveShape.burst),
              size: 44,
              backgroundColor: custom ? colors.tertiaryContainer : color,
              foregroundColor: custom
                  ? colors.onTertiaryContainer
                  : M3EColorTokens.coverForeground,
              icon: selected
                  ? HugeIcons.strokeRoundedTick02
                  : (custom ? HugeIcons.strokeRoundedAdd01 : null),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.labelSmall?.copyWith(
              color: selected
                  ? colors.onSurface
                  : (motion.eInk ? colors.onSurface : colors.onSurfaceVariant),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
