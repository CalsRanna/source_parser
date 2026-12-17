import 'dart:math';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/component/reader/layout/reader_layout_config.dart';
import 'package:wick/component/reader/layout/reader_render_config.dart';
import 'package:wick/component/reader/reader_content_view.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/reader_theme/reader_theme_editor_view_model.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/schema/theme.dart' as schema;
import 'package:wick/util/splitter.dart';
import 'package:wick/util/string_extension.dart';

class LoremIpsum {
  static const int startCode = 0x4E00;
  static const int endCode = 0x9FFF;

  static String content() {
    final random = Random();
    final count = random.nextInt(5) + 20;
    final buffer = StringBuffer();
    buffer.write(title());
    buffer.write('\n\n');
    for (var i = 0; i < count; i++) {
      buffer.write('　　');
      buffer.write(paragraph());
      if (i < count - 1) buffer.write('\n');
    }
    return buffer.toString();
  }

  static String paragraph() {
    final random = Random();
    final count = random.nextInt(9) + 1;
    final buffer = StringBuffer();
    for (var i = 0; i < count; i++) {
      buffer.write(sentence());
    }
    return buffer.toString();
  }

  static String sentence() {
    final random = Random();
    final count = random.nextInt(10) + 5;
    final buffer = StringBuffer();
    for (var i = 0; i < count; i++) {
      buffer.write(_randomCharacter());
      if (i != count - 1 && random.nextDouble() < 0.2) buffer.write('，');
    }
    buffer.write('。');
    return buffer.toString();
  }

  static String title() {
    final random = Random();
    final count = random.nextInt(10) + 5;
    final buffer = StringBuffer();
    for (var i = 0; i < count; i++) {
      buffer.write(_randomCharacter());
    }
    return buffer.toString();
  }

  static String _randomCharacter() {
    final random = Random();
    final charCode = startCode + random.nextInt(endCode - startCode);
    return String.fromCharCode(charCode);
  }
}

@RoutePage()
class ReaderThemeEditorPage extends StatefulWidget {
  final schema.Theme theme;
  const ReaderThemeEditorPage({super.key, required this.theme});

  @override
  State<ReaderThemeEditorPage> createState() => _ReaderThemeEditorPageState();
}

class _FieldDialog extends StatefulWidget {
  final String label;
  final String value;
  const _FieldDialog({required this.label, required this.value});

  @override
  State<_FieldDialog> createState() => _FieldDialogState();
}

class _FieldDialogState extends State<_FieldDialog> {
  late final TextEditingController controller;
  late final FocusNode focusNode;

  @override
  Widget build(BuildContext context) {
    final decimal = widget.value.contains('.');
    return AlertDialog(
      title: Text(widget.label),
      content: TextField(
        focusNode: focusNode,
        controller: controller,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        onSubmitted: handleSubmit,
        decoration: InputDecoration(hintText: widget.label),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => handleSubmit(controller.text),
          child: const Text('确定'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    controller.dispose();
    focusNode.dispose();
    super.dispose();
  }

  void handleSubmit(String value) {
    Navigator.of(context).pop(double.tryParse(value));
  }

  @override
  void initState() {
    super.initState();
    controller = TextEditingController(text: widget.value);
    focusNode = FocusNode()..requestFocus();
  }
}

class _ReaderThemeEditorPageState extends State<ReaderThemeEditorPage> {
  var text = '';
  var contentText = '';
  var size = Size.zero;

  final viewModel = GetIt.instance.get<ReaderThemeEditorViewModel>();

  @override
  Widget build(BuildContext context) {
    final readerView = Watch(
      (_) => ReaderContentView(
        pageProgressText: '1/10 25.25%',
        headerText: '小说名称',
        contentText: contentText,
        isFirstPage: true,
        renderConfig: ReaderRenderConfig(
          theme: viewModel.theme.value,
          layout: ReaderLayoutConfig(
            locale: Localizations.maybeLocaleOf(context),
            textDirection: Directionality.of(context),
            textHeightBehavior: DefaultTextHeightBehavior.maybeOf(context),
            textScaleFactor: MediaQuery.textScalerOf(context).scale(1),
          ),
        ),
      ),
    );
    return PopScope(
      child: Scaffold(
        body: Stack(
          children: [
            readerView,
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: '返回',
                        onPressed: () => context.router.maybePop(),
                        icon: const Icon(
                          HugeIcons.strokeRoundedArrowLeft01,
                          size: 20,
                        ),
                      ),
                      const Spacer(),
                      M3EBadge(widget.theme.name, tone: M3EBadgeTone.secondary),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 16,
              bottom: 16,
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    M3EExpressiveButton(
                      label: '版式设置',
                      icon: HugeIcons.strokeRoundedPaintBoard,
                      variant: M3EButtonVariant.tonal,
                      onPressed: handleTap,
                    ),
                    const SizedBox(height: 12),
                    M3EExpressiveButton(
                      label: '保存主题',
                      icon: HugeIcons.strokeRoundedTick02,
                      onPressed: updateTheme,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  Future<void> handleTap() async {
    await showModalBottomSheet(
      showDragHandle: true,
      context: context,
      builder: (_) => SafeArea(top: false, child: _buildSettingSheet()),
    );
  }

  @override
  void initState() {
    super.initState();
    viewModel.initSignals(widget.theme);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: []);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      text = LoremIpsum.content();
      _initContentText();
    });
  }

  void showChapterSheet() => showSheet(_buildChapterStyleSheet);

  void showContentPaddingSheet() => showSheet(_buildContentPaddingSheet);
  void showContentSheet() => showSheet(_buildContentStyleSheet);
  void showFooterPaddingSheet() => showSheet(_buildFooterPaddingSheet);
  void showFooterSheet() => showSheet(_buildFooterStyleSheet);
  void showHeaderPaddingSheet() => showSheet(_buildHeaderPaddingSheet);
  void showHeaderSheet() => showSheet(_buildHeaderStyleSheet);
  void showSheet(Widget Function() builder) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Watch((_) => builder()),
        ),
      ),
    );
  }

  void updateTheme() {
    viewModel.storeTheme();
    context.router.maybePop();
  }

  Widget _buildChapterStyleSheet() {
    final theme = viewModel.theme.value;
    return _buildStyleSheet('标题样式', [
      _SliderTile(
        label: '字体大小',
        value: theme.chapterFontSize,
        max: 48.0,
        min: 12.0,
        onChanged: viewModel.updateChapterFontSize,
      ),
      _SliderTile(
        label: '字重',
        value: theme.chapterFontWeight.toDouble(),
        max: 9.0,
        min: 1.0,
        fractionDigits: 0,
        onChanged: viewModel.updateChapterFontWeight,
      ),
      _SliderTile(
        label: '行高',
        value: theme.chapterHeight,
        max: 4.0,
        min: 1.0,
        onChanged: viewModel.updateChapterHeight,
      ),
      _SliderTile(
        label: '字间距',
        value: theme.chapterLetterSpacing,
        onChanged: viewModel.updateChapterLetterSpacing,
      ),
      _SliderTile(
        label: '词间距',
        value: theme.chapterWordSpacing,
        onChanged: viewModel.updateChapterWordSpacing,
      ),
    ]);
  }

  Widget _buildContentPaddingSheet() {
    final theme = viewModel.theme.value;
    return _buildStyleSheet('正文边距', [
      _SliderTile(
        label: '上边距',
        value: theme.contentPaddingTop,
        max: 64.0,
        onChanged: viewModel.updateContentPaddingTop,
      ),
      _SliderTile(
        label: '下边距',
        value: theme.contentPaddingBottom,
        max: 64.0,
        onChanged: viewModel.updateContentPaddingBottom,
      ),
      _SliderTile(
        label: '左边距',
        value: theme.contentPaddingLeft,
        max: 64.0,
        onChanged: viewModel.updateContentPaddingLeft,
      ),
      _SliderTile(
        label: '右边距',
        value: theme.contentPaddingRight,
        max: 64.0,
        onChanged: viewModel.updateContentPaddingRight,
      ),
    ]);
  }

  Widget _buildContentStyleSheet() {
    final theme = viewModel.theme.value;
    return _buildStyleSheet('正文样式', [
      _SliderTile(
        label: '字体大小',
        value: theme.contentFontSize,
        max: 48.0,
        min: 12.0,
        onChanged: viewModel.updateContentFontSize,
      ),
      _SliderTile(
        label: '字重',
        value: theme.contentFontWeight.toDouble(),
        max: 9.0,
        min: 1.0,
        fractionDigits: 0,
        onChanged: viewModel.updateContentFontWeight,
      ),
      _SliderTile(
        label: '行高',
        value: theme.contentHeight,
        max: 4.0,
        min: 1.0,
        onChanged: viewModel.updateContentHeight,
      ),
      _SliderTile(
        label: '字间距',
        value: theme.contentLetterSpacing,
        onChanged: viewModel.updateContentLetterSpacing,
      ),
      _SliderTile(
        label: '词间距',
        value: theme.contentWordSpacing,
        onChanged: viewModel.updateContentWordSpacing,
      ),
    ]);
  }

  Widget _buildFooterPaddingSheet() {
    final theme = viewModel.theme.value;
    return _buildStyleSheet('页脚边距', [
      _SliderTile(
        label: '上边距',
        value: theme.footerPaddingTop,
        max: 64.0,
        onChanged: viewModel.updateFooterPaddingTop,
      ),
      _SliderTile(
        label: '下边距',
        value: theme.footerPaddingBottom,
        max: 64.0,
        onChanged: viewModel.updateFooterPaddingBottom,
      ),
      _SliderTile(
        label: '左边距',
        value: theme.footerPaddingLeft,
        max: 64.0,
        onChanged: viewModel.updateFooterPaddingLeft,
      ),
      _SliderTile(
        label: '右边距',
        value: theme.footerPaddingRight,
        max: 64.0,
        onChanged: viewModel.updateFooterPaddingRight,
      ),
    ]);
  }

  Widget _buildFooterStyleSheet() {
    final theme = viewModel.theme.value;
    return _buildStyleSheet('页脚样式', [
      _SliderTile(
        label: '字体大小',
        value: theme.footerFontSize,
        max: 24.0,
        min: 10.0,
        onChanged: viewModel.updateFooterFontSize,
      ),
      _SliderTile(
        label: '字重',
        value: theme.footerFontWeight.toDouble(),
        max: 9.0,
        min: 1.0,
        fractionDigits: 0,
        onChanged: viewModel.updateFooterFontWeight,
      ),
      _SliderTile(
        label: '行高',
        value: theme.footerHeight,
        max: 4.0,
        min: 1.0,
        onChanged: viewModel.updateFooterHeight,
      ),
      _SliderTile(
        label: '字间距',
        value: theme.footerLetterSpacing,
        onChanged: viewModel.updateFooterLetterSpacing,
      ),
      _SliderTile(
        label: '词间距',
        value: theme.footerWordSpacing,
        onChanged: viewModel.updateFooterWordSpacing,
      ),
    ]);
  }

  Widget _buildHeaderPaddingSheet() {
    final theme = viewModel.theme.value;
    return _buildStyleSheet('页头边距', [
      _SliderTile(
        label: '上边距',
        value: theme.headerPaddingTop,
        max: 64.0,
        onChanged: viewModel.updateHeaderPaddingTop,
      ),
      _SliderTile(
        label: '下边距',
        value: theme.headerPaddingBottom,
        max: 64.0,
        onChanged: viewModel.updateHeaderPaddingBottom,
      ),
      _SliderTile(
        label: '左边距',
        value: theme.headerPaddingLeft,
        max: 64.0,
        onChanged: viewModel.updateHeaderPaddingLeft,
      ),
      _SliderTile(
        label: '右边距',
        value: theme.headerPaddingRight,
        max: 64.0,
        onChanged: viewModel.updateHeaderPaddingRight,
      ),
    ]);
  }

  Widget _buildHeaderStyleSheet() {
    final theme = viewModel.theme.value;
    return _buildStyleSheet('页头样式', [
      _SliderTile(
        label: '字体大小',
        value: theme.headerFontSize,
        max: 24.0,
        min: 10.0,
        onChanged: viewModel.updateHeaderFontSize,
      ),
      _SliderTile(
        label: '字重',
        value: theme.headerFontWeight.toDouble(),
        max: 9.0,
        min: 1.0,
        fractionDigits: 0,
        onChanged: viewModel.updateHeaderFontWeight,
      ),
      _SliderTile(
        label: '行高',
        value: theme.headerHeight,
        max: 4.0,
        min: 1.0,
        onChanged: viewModel.updateHeaderHeight,
      ),
      _SliderTile(
        label: '字间距',
        value: theme.headerLetterSpacing,
        onChanged: viewModel.updateHeaderLetterSpacing,
      ),
      _SliderTile(
        label: '词间距',
        value: theme.headerWordSpacing,
        onChanged: viewModel.updateHeaderWordSpacing,
      ),
    ]);
  }

  Widget _buildStyleSheet(String title, List<Widget> sliders) {
    return ListView(
      shrinkWrap: true,
      children: [
        _SheetTitle(title),
        M3ESegmentedListSection(padding: EdgeInsets.zero, children: sliders),
      ],
    );
  }

  Widget _buildSettingSheet() {
    return Watch((context) {
      final theme = viewModel.theme.value;
      final background = theme.backgroundColor.toColor();
      return ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          const _SheetTitle('外观设置'),
          M3ESegmentedListSection(
            padding: EdgeInsets.zero,
            children: [
              M3ESegmentedListTile(
                leading: const M3ESegmentedLead(
                  icon: HugeIcons.strokeRoundedColors,
                ),
                titleText: '背景颜色',
                trailing: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: background,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: context.colorScheme.outlineVariant,
                    ),
                  ),
                ),
                onTap: () async {
                  final result = await ReaderThemeEditorColorPickerRoute(
                    initialColor: background,
                  ).push<Color>(context);
                  if (result != null) {
                    viewModel.updateBackgroundColor(result);
                  }
                },
              ),
              M3ESegmentedListTile(
                leading: const M3ESegmentedLead(
                  icon: HugeIcons.strokeRoundedImage01,
                ),
                titleText: '背景图片',
                trailing: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    theme.backgroundImage.isEmpty
                        ? 'asset/image/kraft_paper.jpg'
                        : theme.backgroundImage,
                    fit: BoxFit.cover,
                    height: 28,
                    width: 28,
                  ),
                ),
                onTap: () async {
                  final result = await ReaderThemeEditorImageSelectorRoute()
                      .push<String>(context);
                  if (result != null && result.isNotEmpty) {
                    viewModel.updateBackgroundImage(result);
                  }
                },
              ),
            ],
          ),
          M3ESectionLabel(
            '版式样式',
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
          ),
          M3ESegmentedListSection(
            padding: EdgeInsets.zero,
            children: [
              _styleTile(
                icon: HugeIcons.strokeRoundedTextFont,
                title: '页头样式',
                onTap: showHeaderSheet,
              ),
              _styleTile(
                icon: HugeIcons.strokeRoundedTextFont,
                title: '正文样式',
                onTap: showContentSheet,
              ),
              _styleTile(
                icon: HugeIcons.strokeRoundedTextFont,
                title: '标题样式',
                onTap: showChapterSheet,
              ),
              _styleTile(
                icon: HugeIcons.strokeRoundedTextFont,
                title: '页脚样式',
                onTap: showFooterSheet,
              ),
            ],
          ),
          M3ESectionLabel(
            '页边距',
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
          ),
          M3ESegmentedListSection(
            padding: EdgeInsets.zero,
            children: [
              _styleTile(
                icon: HugeIcons.strokeRoundedSlidersHorizontal,
                title: '页头边距',
                onTap: showHeaderPaddingSheet,
              ),
              _styleTile(
                icon: HugeIcons.strokeRoundedSlidersHorizontal,
                title: '正文边距',
                onTap: showContentPaddingSheet,
              ),
              _styleTile(
                icon: HugeIcons.strokeRoundedSlidersHorizontal,
                title: '页脚边距',
                onTap: showFooterPaddingSheet,
              ),
            ],
          ),
        ],
      );
    });
  }

  Future<void> _initContentText() async {
    final mediaQueryData = MediaQuery.of(context);
    final contentPaddingHorizontal =
        viewModel.theme.value.contentPaddingLeft +
        viewModel.theme.value.contentPaddingRight;
    final width = mediaQueryData.size.width - contentPaddingHorizontal;
    final contentPaddingVertical =
        viewModel.theme.value.contentPaddingTop +
        viewModel.theme.value.contentPaddingBottom;
    var height = mediaQueryData.size.height - contentPaddingVertical;
    final headerPaddingVertical =
        viewModel.theme.value.headerPaddingTop +
        viewModel.theme.value.headerPaddingBottom;
    height -=
        (headerPaddingVertical +
        viewModel.theme.value.headerHeight *
            viewModel.theme.value.headerFontSize);
    final footerPaddingVertical =
        viewModel.theme.value.footerPaddingTop +
        viewModel.theme.value.footerPaddingBottom;
    height -=
        (footerPaddingVertical +
        viewModel.theme.value.footerHeight *
            viewModel.theme.value.footerFontSize);
    setState(() {
      size = Size(width, height);
    });
    final pages = Splitter(
      size: size,
      renderConfig: ReaderRenderConfig(theme: viewModel.theme.value),
    ).split(text);
    setState(() {
      contentText = pages.first;
    });
  }

  Widget _styleTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return M3ESegmentedListTile(
      leading: M3ESegmentedLead(icon: icon),
      titleText: title,
      trailing: Icon(
        HugeIcons.strokeRoundedArrowRight01,
        size: 18,
        color: context.colorScheme.onSurfaceVariant,
      ),
      onTap: onTap,
    );
  }
}

class _SheetTitle extends StatelessWidget {
  final String title;
  const _SheetTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Text(
        title,
        style: context.m3eText.titleLargeEmphasized.copyWith(
          color: context.colorScheme.onSurface,
        ),
      ),
    );
  }
}

class _SliderTile extends StatefulWidget {
  final String label;
  final double value;
  final void Function(double)? onChanged;
  final double min;
  final double max;
  final int fractionDigits;

  const _SliderTile({
    required this.label,
    required this.value,
    this.onChanged,
    this.min = 0.0,
    this.max = 1.0,
    this.fractionDigits = 2,
  });

  @override
  State<_SliderTile> createState() => _SliderTileState();
}

class _SliderTileState extends State<_SliderTile> {
  late double sliderValue;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    return Material(
      color: motion.eInk ? colors.surface : colors.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.label,
                    style: context.m3eText.bodyMediumEmphasized.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
                SizedBox(
                  width: 72,
                  height: 48,
                  child: M3EInkWell(
                    onTap: showFieldDialog,
                    borderRadius: BorderRadius.circular(M3ERadius.full),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 8,
                      ),
                      child: Container(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer,
                          borderRadius: BorderRadius.circular(M3ERadius.full),
                        ),
                        child: Text(
                          sliderValue.toStringAsFixed(widget.fractionDigits),
                          style: context.m3eText.labelLargeEmphasized.copyWith(
                            color: colors.onSecondaryContainer,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Slider(
              value: sliderValue,
              onChanged: handleChanged,
              max: widget.max,
              min: widget.min,
            ),
          ],
        ),
      ),
    );
  }

  @override
  void didUpdateWidget(covariant _SliderTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      sliderValue = widget.value.clamp(widget.min, widget.max);
    }
  }

  void handleChanged(double value) {
    setState(() => sliderValue = value);
    widget.onChanged?.call(value);
  }

  @override
  void initState() {
    super.initState();
    sliderValue = widget.value.clamp(widget.min, widget.max);
  }

  Future<void> showFieldDialog() async {
    final text = sliderValue.toStringAsFixed(widget.fractionDigits);
    final value = await showDialog<double>(
      context: context,
      builder: (_) => _FieldDialog(label: widget.label, value: text),
    );
    if (value == null) return;
    final clamped = value.clamp(widget.min, widget.max);
    setState(() => sliderValue = clamped);
    widget.onChanged?.call(clamped);
  }
}
