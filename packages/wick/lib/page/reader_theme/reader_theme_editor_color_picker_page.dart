import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';
import 'package:wick/util/color_extension.dart';
import 'package:wick/util/string_extension.dart';

@RoutePage()
class ReaderThemeEditorColorPickerPage extends StatefulWidget {
  final Color? initialColor;
  const ReaderThemeEditorColorPickerPage({super.key, this.initialColor});

  @override
  State<ReaderThemeEditorColorPickerPage> createState() =>
      _ReaderThemeEditorColorPickerPageState();
}

class _HexColor extends StatelessWidget {
  final TextEditingController controller;
  final void Function(Color)? onColorChanged;

  const _HexColor({required this.controller, this.onColorChanged});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Text(
            'HEX',
            style: context.m3eText.labelMediumEmphasized.copyWith(
              color: colors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: controller,
              decoration: const InputDecoration.collapsed(
                hintText: '#RRGGBBAA',
              ),
              style: context.textTheme.bodyMedium,
              onSubmitted: handleSubmitted,
            ),
          ),
        ],
      ),
    );
  }

  void handleSubmitted(String value) {
    final color = value.toColor();
    if (color == null) return;
    controller.text = color.toHex() ?? controller.text;
    onColorChanged?.call(color);
  }
}

class _HueSlider extends StatelessWidget {
  final double hue;
  final double width;
  final ValueChanged<double> onChanged;

  const _HueSlider({
    required this.hue,
    required this.onChanged,
    required this.width,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final left = (hue / 360 * width - 4).clamp(0.0, width - 8);
    final indicator = Container(
      width: 8,
      height: 32,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        color: colors.surface,
        border: Border.all(color: colors.outline),
      ),
    );
    final customPaint = CustomPaint(
      painter: _HueSliderPainter(),
      child: SizedBox(
        width: width,
        height: 32,
        child: Stack(
          children: [Positioned(left: left, child: indicator)],
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: M3EGestureRegion(
        onPanUpdate: (details) => _update(details.localPosition.dx),
        onTapDown: (details) => _update(details.localPosition.dx),
        child: customPaint,
      ),
    );
  }

  void _update(double dx) {
    final ratio = (dx / width).clamp(0.0, 1.0);
    onChanged(ratio * 360);
  }
}

class _HueSliderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final colors = List.generate(
      7,
      (index) => HSVColor.fromAHSV(1, index * 60, 1, 1).toColor(),
    );
    final gradient = LinearGradient(colors: colors);
    canvas.drawRect(rect, Paint()..shader = gradient.createShader(rect));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ReaderThemeEditorColorPickerPageState
    extends State<ReaderThemeEditorColorPickerPage> {
  final hexController = TextEditingController();
  final redController = TextEditingController();
  final greenController = TextEditingController();
  final blueController = TextEditingController();
  double hue = 180;
  double saturation = 0.5;
  double value = 0.5;
  double alpha = 1.0;

  Color get _currentColor =>
      HSVColor.fromAHSV(alpha, hue, saturation, value).toColor();

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final current = _currentColor;
    final hex = (current.toHex() ?? '#FF000000').toUpperCase();
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: const Text('选择颜色'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton.filledTonal(
              tooltip: '完成',
              onPressed: () => Navigator.of(context).pop(current),
              icon: const Icon(HugeIcons.strokeRoundedTick02, size: 20),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: M3EResponsiveContent(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                M3ESurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: current,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: colors.outlineVariant),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '颜色预览',
                              style: context.m3eText.labelLargeEmphasized
                                  .copyWith(color: colors.primary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              hex,
                              style: context.textTheme.titleMedium?.copyWith(
                                color: colors.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                M3ESurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) =>
                            _SaturationValuePicker(
                              hue: hue,
                              saturation: saturation,
                              value: value,
                              width: constraints.maxWidth,
                              height: 180,
                              onChanged: handleSaturationValueChanged,
                            ),
                      ),
                      const SizedBox(height: 16),
                      LayoutBuilder(
                        builder: (context, constraints) => _HueSlider(
                          hue: hue,
                          width: constraints.maxWidth,
                          onChanged: handleHueChanged,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            '透明度',
                            style: context.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              value: alpha,
                              onChanged: handleAlphaChanged,
                            ),
                          ),
                          SizedBox(
                            width: 40,
                            child: Text(
                              '${(alpha * 100).round()}%',
                              textAlign: TextAlign.right,
                              style: context.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                M3ESurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '数值',
                        style: context.m3eText.labelLargeEmphasized.copyWith(
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _HexColor(
                        controller: hexController,
                        onColorChanged: handleColorChanged,
                      ),
                      const SizedBox(height: 12),
                      _RgbColor(
                        redController: redController,
                        greenController: greenController,
                        blueController: blueController,
                        onColorChanged: handleColorChanged,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    hexController.dispose();
    redController.dispose();
    greenController.dispose();
    blueController.dispose();
    super.dispose();
  }

  void handleAlphaChanged(double nextAlpha) {
    setState(() => alpha = nextAlpha);
    _calculateColor();
  }

  void handleColorChanged(Color color) {
    final hsv = HSVColor.fromColor(color);
    setState(() {
      hue = hsv.hue;
      saturation = hsv.saturation;
      value = hsv.value;
    });
    _calculateColor();
  }

  void handleHueChanged(double nextHue) {
    setState(() => hue = nextHue);
    _calculateColor();
  }

  void handleSaturationValueChanged(double nextSaturation, double nextValue) {
    setState(() {
      saturation = nextSaturation;
      value = nextValue;
    });
    _calculateColor();
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initialColor;
    if (initial != null) {
      final hsv = HSVColor.fromColor(initial);
      hue = hsv.hue;
      saturation = hsv.saturation;
      value = hsv.value;
      alpha = initial.a;
    }
    _calculateColor();
  }

  void _calculateColor() {
    final color = _currentColor;
    final hex = color.toHex() ?? '#FF000000';
    final red = int.tryParse(hex.substring(3, 5), radix: 16) ?? 255;
    final green = int.tryParse(hex.substring(5, 7), radix: 16) ?? 255;
    final blue = int.tryParse(hex.substring(7, 9), radix: 16) ?? 255;
    hexController.text = hex;
    redController.text = red.toString();
    greenController.text = green.toString();
    blueController.text = blue.toString();
  }
}

class _RgbColor extends StatelessWidget {
  final TextEditingController redController;
  final TextEditingController greenController;
  final TextEditingController blueController;
  final void Function(Color)? onColorChanged;

  const _RgbColor({
    required this.redController,
    required this.greenController,
    required this.blueController,
    this.onColorChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _tile(context, redController, 'R')),
        const SizedBox(width: 8),
        Expanded(child: _tile(context, greenController, 'G')),
        const SizedBox(width: 8),
        Expanded(child: _tile(context, blueController, 'B')),
      ],
    );
  }

  void handleSubmitted(String value) {
    final red = (int.tryParse(redController.text) ?? 0).clamp(0, 255);
    final green = (int.tryParse(greenController.text) ?? 0).clamp(0, 255);
    final blue = (int.tryParse(blueController.text) ?? 0).clamp(0, 255);
    redController.text = red.toString();
    greenController.text = green.toString();
    blueController.text = blue.toString();
    onColorChanged?.call(M3EColorTokens.fromRgb(red, green, blue));
  }

  Widget _tile(
    BuildContext context,
    TextEditingController controller,
    String label,
  ) {
    final colors = context.colorScheme;
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: context.m3eText.labelMediumEmphasized.copyWith(
              color: colors.primary,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: TextField(
              controller: controller,
              textAlign: TextAlign.center,
              decoration: InputDecoration.collapsed(hintText: label),
              style: context.textTheme.bodyMedium,
              keyboardType: TextInputType.number,
              onSubmitted: (value) => handleSubmitted(value),
            ),
          ),
        ],
      ),
    );
  }
}

class _SaturationValuePainter extends CustomPainter {
  final double hue;

  const _SaturationValuePainter({required this.hue});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final fullSaturationColor = HSVColor.fromAHSV(1, hue, 1, 1).toColor();
    final saturationGradient = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [M3EColorTokens.coverForeground, fullSaturationColor],
    );
    canvas.drawRect(
      rect,
      Paint()..shader = saturationGradient.createShader(rect),
    );
    final valueGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [M3EColorTokens.transparent, M3EColorTokens.coverScrim],
    );
    canvas.drawRect(rect, Paint()..shader = valueGradient.createShader(rect));
  }

  @override
  bool shouldRepaint(covariant _SaturationValuePainter oldDelegate) =>
      hue != oldDelegate.hue;
}

class _SaturationValuePicker extends StatelessWidget {
  final double hue;
  final double saturation;
  final double value;
  final double width;
  final double height;
  final void Function(double, double) onChanged;

  const _SaturationValuePicker({
    required this.hue,
    required this.saturation,
    required this.value,
    required this.width,
    required this.height,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final indicator = Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: M3EColorTokens.coverForeground, width: 2),
      ),
    );
    final left = (saturation * width - 8).clamp(0.0, width - 16);
    final top = ((1 - value) * height - 8).clamp(0.0, height - 16);
    final customPaint = CustomPaint(
      painter: _SaturationValuePainter(hue: hue),
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          children: [Positioned(left: left, top: top, child: indicator)],
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: M3EGestureRegion(
        onPanUpdate: (details) => _update(details.localPosition),
        onTapDown: (details) => _update(details.localPosition),
        child: customPaint,
      ),
    );
  }

  void _update(Offset local) {
    final nextSaturation = (local.dx / width).clamp(0.0, 1.0);
    final nextValue = 1 - (local.dy / height).clamp(0.0, 1.0);
    onChanged(nextSaturation, nextValue);
  }
}
