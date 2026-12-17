import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// 设计系统颜色 token，用于无法直接映射到 ColorScheme 的语义场景
/// （封面蒙层文字、阅读画布、取色器等）。
class M3EColorTokens {
  static const Color coverForeground = Color(0xFFFFFFFF);
  static const Color coverScrim = Color(0xFF000000);
  static const Color transparent = Color(0x00000000);
  static const Color readerBlack = Color(0xFF000000);
  static const Color readerWhite = Color(0xFFFFFFFF);

  /// 为背景蒙层/状态层叠加透明度（仅供设计规范允许的 scrim/overlay 场景）。
  static Color applyOpacity(Color color, double opacity) =>
      color.withValues(alpha: opacity);

  /// 由 RGB 通道构造不透明颜色（供取色器等动态颜色场景）。
  static Color fromRgb(int red, int green, int blue) =>
      Color.fromARGB(255, red, green, blue);

  static final Map<String, Color> _coverCache = <String, Color>{};
  static const int _coverCacheLimit = 24;

  /// 从封面图提取主色（带内存 LRU 缓存），失败时返回 null。
  static Future<Color?> fromCoverImage(ImageProvider provider) async {
    final key = provider.toString();
    final cached = _coverCache[key];
    if (cached != null) return cached;
    try {
      final stream = provider.resolve(const ImageConfiguration());
      final completer = Completer<ui.Image>();
      late ImageStreamListener listener;
      listener = ImageStreamListener(
        (info, _) {
          if (!completer.isCompleted) completer.complete(info.image);
          stream.removeListener(listener);
        },
        onError: (_, __) {
          if (!completer.isCompleted) completer.completeError('decode failed');
          stream.removeListener(listener);
        },
      );
      stream.addListener(listener);
      final image = await completer.future;
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (bytes == null) return null;
      final data = bytes.buffer.asUint8List();
      var r = 0.0, g = 0.0, b = 0.0, count = 0.0;
      // 采样步长：每张图采约 400 个像素，避免逐像素扫描。
      final totalPixels = bytes.lengthInBytes ~/ 4;
      final step = (totalPixels ~/ 400).clamp(1, totalPixels);
      for (var i = 0; i < totalPixels; i += step) {
        final p = i * 4;
        final a = data[p + 3];
        if (a < 128) continue;
        final pr = data[p].toDouble();
        final pg = data[p + 1].toDouble();
        final pb = data[p + 2].toDouble();
        // 忽略极亮/极暗（多为纯白边框或阴影），保留更有辨识度的中间调。
        final luma = 0.299 * pr + 0.587 * pg + 0.114 * pb;
        if (luma < 12 || luma > 243) continue;
        r += pr;
        g += pg;
        b += pb;
        count += 1;
      }
      if (count == 0) return null;
      final color = Color.fromARGB(
        255,
        (r / count).round(),
        (g / count).round(),
        (b / count).round(),
      );
      if (_coverCache.length >= _coverCacheLimit) {
        _coverCache.remove(_coverCache.keys.first);
      }
      _coverCache[key] = color;
      return color;
    } catch (_) {
      return null;
    }
  }

  /// 基于封面主色生成局部 ColorScheme（保持当前明暗与 expressive 风格）。
  static ColorScheme coverScheme({
    required Color seed,
    required Brightness brightness,
  }) {
    return ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.expressive,
    );
  }
}

/// 主题附加开关（封面局部取色、阅读器工具栏配色等）。
class M3EAppearance extends ThemeExtension<M3EAppearance> {
  final bool coverDynamicColor;
  final bool readerToolbarVibrant;

  const M3EAppearance({
    this.coverDynamicColor = true,
    this.readerToolbarVibrant = false,
  });

  @override
  M3EAppearance copyWith({
    bool? coverDynamicColor,
    bool? readerToolbarVibrant,
  }) {
    return M3EAppearance(
      coverDynamicColor: coverDynamicColor ?? this.coverDynamicColor,
      readerToolbarVibrant:
          readerToolbarVibrant ?? this.readerToolbarVibrant,
    );
  }

  @override
  M3EAppearance lerp(M3EAppearance? other, double t) {
    if (other == null) return this;
    return t < 0.5 ? this : other;
  }
}
