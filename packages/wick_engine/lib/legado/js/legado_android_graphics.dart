import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// `android.graphics` 常用兼容子集（Bitmap / BitmapFactory / Canvas / Paint / Rect）。
///
/// 位图由宿主侧使用 `package:image` 解码、绘制与编码，JS 侧仅持有位图 id，
/// 避免把像素数据复制到 QuickJS 堆中。
class LegadoAndroidGraphics {
  static const int _maxBitmaps = 32;

  final LinkedHashMap<int, _AndroidBitmap> _bitmaps =
      LinkedHashMap<int, _AndroidBitmap>();

  int _nextId = 1;

  /// 当前缓存的位图数量。
  int get bitmapCount => _bitmaps.length;

  Object? call(String method, List<Object?> args) {
    switch (method) {
      case 'decodeByteArray':
        return _decodeByteArray(args);
      case 'createBitmap':
        return _createBitmap(args);
      case 'createBitmapRegion':
        return _createBitmapRegion(args);
      case 'createScaledBitmap':
        return _createScaledBitmap(args);
      case 'getWidth':
        return _bitmap(args, 0).image.width;
      case 'getHeight':
        return _bitmap(args, 0).image.height;
      case 'getPixel':
        return _getPixel(args);
      case 'setPixel':
        _setPixel(args);
        return null;
      case 'eraseColor':
        _fillBitmap(_bitmap(args, 0).image, _int(args, 1) ?? 0);
        return null;
      case 'recycle':
        final id = _int(args, 0);
        if (id != null) _bitmaps.remove(id);
        return null;
      case 'isRecycled':
        final id = _int(args, 0);
        return id == null || !_bitmaps.containsKey(id);
      case 'compress':
        return _compress(args);
      case 'drawBitmap':
        _drawBitmap(args);
        return null;
      case 'drawColor':
        _fillBitmap(_bitmap(args, 0).image, _int(args, 1) ?? 0);
        return null;
      case 'drawRect':
        _drawRect(args);
        return null;
      default:
        throw StateError('android.graphics.$method 暂不支持');
    }
  }

  /// 释放全部位图（测试或重置运行时使用）。
  void reset() {
    _bitmaps.clear();
    _nextId = 1;
  }

  _AndroidBitmap _bitmap(List<Object?> args, int index) {
    final id = index < args.length ? _int(args, index) : null;
    final bitmap = id == null ? null : _bitmaps[id];
    if (bitmap == null) {
      throw StateError('Bitmap 不存在或已回收');
    }
    return bitmap;
  }

  void _blendPixel(img.Image destination, int x, int y, int color) {
    final sa = (color >> 24) & 255;
    if (sa == 0) return;
    final sr = (color >> 16) & 255;
    final sg = (color >> 8) & 255;
    final sb = color & 255;
    if (sa == 255) {
      destination.setPixelRgba(x, y, sr, sg, sb, 255);
      return;
    }
    final dp = destination.getPixel(x, y);
    final da = destination.numChannels >= 4 ? dp.a.toInt().clamp(0, 255) : 255;
    final dr = dp.r.toInt().clamp(0, 255);
    final dg = dp.g.toInt().clamp(0, 255);
    final db = dp.b.toInt().clamp(0, 255);
    final inverse = 255 - sa;
    final outA = sa + ((da * inverse) ~/ 255);
    final outR = (sr * sa + ((dr * da * inverse) ~/ 255)) ~/ outA;
    final outG = (sg * sa + ((dg * da * inverse) ~/ 255)) ~/ outA;
    final outB = (sb * sa + ((db * da * inverse) ~/ 255)) ~/ outA;
    destination.setPixelRgba(x, y, outR, outG, outB, outA);
  }

  void _checkPixel(img.Image bitmap, int x, int y) {
    if (x < 0 || y < 0 || x >= bitmap.width || y >= bitmap.height) {
      throw StateError('像素坐标超出位图范围: ($x, $y)');
    }
  }

  List<int> _compress(List<Object?> args) {
    final bitmap = _bitmap(args, 0).image;
    final format = (args.length > 1 ? args[1] : 'PNG').toString().toUpperCase();
    final quality = ((_int(args, 2) ?? 100).clamp(0, 100));
    if (format.contains('JPEG') || format.contains('JPG')) {
      return img.encodeJpg(bitmap, quality: quality);
    }
    // image 4.x 无 WebP 编码器，WEBP 请求回退为 PNG 以保证输出仍可解码。
    return img.encodePng(bitmap);
  }

  int? _createBitmap(List<Object?> args) {
    final width = _int(args, 0) ?? 0;
    final height = _int(args, 1) ?? 0;
    if (width <= 0 || height <= 0) {
      throw StateError('width and height must be > 0');
    }
    final image = img.Image(width: width, height: height, numChannels: 4);
    return _store(image);
  }

  int? _createBitmapRegion(List<Object?> args) {
    final source = _bitmap(args, 0).image;
    final x = _int(args, 1) ?? 0;
    final y = _int(args, 2) ?? 0;
    final width = _int(args, 3) ?? 0;
    final height = _int(args, 4) ?? 0;
    if (width <= 0 || height <= 0) {
      throw StateError('width and height must be > 0');
    }
    if (x < 0 ||
        y < 0 ||
        x + width > source.width ||
        y + height > source.height) {
      throw StateError('x, y, width, height must be within bitmap bounds');
    }
    final out = img.Image(width: width, height: height, numChannels: 4);
    for (var dy = 0; dy < height; dy++) {
      for (var dx = 0; dx < width; dx++) {
        final p = source.getPixel(x + dx, y + dy);
        out.setPixelRgba(
          dx,
          dy,
          p.r.toInt() & 255,
          p.g.toInt() & 255,
          p.b.toInt() & 255,
          source.numChannels >= 4 ? p.a.toInt() & 255 : 255,
        );
      }
    }
    return _store(out);
  }

  int? _createScaledBitmap(List<Object?> args) {
    final source = _bitmap(args, 0).image;
    final width = _int(args, 1) ?? 0;
    final height = _int(args, 2) ?? 0;
    if (width <= 0 || height <= 0) {
      throw StateError('width and height must be > 0');
    }
    final out = img.Image(width: width, height: height, numChannels: 4);
    for (var dy = 0; dy < height; dy++) {
      final sy = ((dy * source.height) ~/ height).clamp(0, source.height - 1);
      for (var dx = 0; dx < width; dx++) {
        final sx = ((dx * source.width) ~/ width).clamp(0, source.width - 1);
        final p = source.getPixel(sx, sy);
        out.setPixelRgba(
          dx,
          dy,
          p.r.toInt() & 255,
          p.g.toInt() & 255,
          p.b.toInt() & 255,
          source.numChannels >= 4 ? p.a.toInt() & 255 : 255,
        );
      }
    }
    return _store(out);
  }

  int? _decodeByteArray(List<Object?> args) {
    final bytes = _toBytes(args.isEmpty ? null : args[0]);
    if (bytes == null) return null;
    final offset = _int(args, 1) ?? 0;
    final length = _int(args, 2) ?? bytes.length - offset;
    if (offset < 0 || length <= 0 || offset + length > bytes.length) {
      return null;
    }
    final slice = offset == 0 && length == bytes.length
        ? bytes
        : bytes.sublist(offset, offset + length);
    img.Image? decoded;
    try {
      decoded = img.decodeImage(Uint8List.fromList(slice));
    } catch (_) {
      decoded = null;
    }
    if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
      return null;
    }
    return _store(decoded);
  }

  void _drawBitmap(List<Object?> args) {
    final destination = _bitmap(args, 0).image;
    final source = _bitmap(args, 1).image;
    final srcRect =
        _parseRect(args.length > 2 ? args[2] : null) ??
        _AndroidRect(0, 0, source.width, source.height);
    final dstRect = _parseRect(args.length > 3 ? args[3] : null);
    if (dstRect == null || dstRect.width <= 0 || dstRect.height <= 0) {
      return;
    }
    final srcLeft = math.max(srcRect.left, 0);
    final srcTop = math.max(srcRect.top, 0);
    final srcRight = math.min(srcRect.right, source.width);
    final srcBottom = math.min(srcRect.bottom, source.height);
    final srcW = srcRight - srcLeft;
    final srcH = srcBottom - srcTop;
    if (srcW <= 0 || srcH <= 0) return;
    final dstW = dstRect.width;
    final dstH = dstRect.height;
    for (var dy = dstRect.top; dy < dstRect.bottom; dy++) {
      if (dy < 0 || dy >= destination.height) continue;
      final sy =
          srcTop + (((dy - dstRect.top) * srcH) ~/ dstH).clamp(0, srcH - 1);
      for (var dx = dstRect.left; dx < dstRect.right; dx++) {
        if (dx < 0 || dx >= destination.width) continue;
        final sx =
            srcLeft + (((dx - dstRect.left) * srcW) ~/ dstW).clamp(0, srcW - 1);
        final sp = source.getPixel(sx, sy);
        final sa = source.numChannels >= 4 ? sp.a.toInt().clamp(0, 255) : 255;
        if (sa == 0) continue;
        final sr = sp.r.toInt().clamp(0, 255);
        final sg = sp.g.toInt().clamp(0, 255);
        final sb = sp.b.toInt().clamp(0, 255);
        if (sa == 255) {
          destination.setPixelRgba(dx, dy, sr, sg, sb, 255);
          continue;
        }
        final dp = destination.getPixel(dx, dy);
        final da = destination.numChannels >= 4
            ? dp.a.toInt().clamp(0, 255)
            : 255;
        final dr = dp.r.toInt().clamp(0, 255);
        final dg = dp.g.toInt().clamp(0, 255);
        final db = dp.b.toInt().clamp(0, 255);
        final inverse = 255 - sa;
        final outA = sa + ((da * inverse) ~/ 255);
        final outR = (sr * sa + ((dr * da * inverse) ~/ 255)) ~/ outA;
        final outG = (sg * sa + ((dg * da * inverse) ~/ 255)) ~/ outA;
        final outB = (sb * sa + ((db * da * inverse) ~/ 255)) ~/ outA;
        destination.setPixelRgba(dx, dy, outR, outG, outB, outA);
      }
    }
  }

  void _drawRect(List<Object?> args) {
    final destination = _bitmap(args, 0).image;
    final rect = _parseRect(args.length > 1 ? args[1] : null);
    final color = _int(args, 2) ?? 0;
    if (rect == null) return;
    final left = math.max(rect.left, 0);
    final top = math.max(rect.top, 0);
    final right = math.min(rect.right, destination.width);
    final bottom = math.min(rect.bottom, destination.height);
    for (var y = top; y < bottom; y++) {
      for (var x = left; x < right; x++) {
        _blendPixel(destination, x, y, color);
      }
    }
  }

  void _fillBitmap(img.Image bitmap, int color) {
    final a = (color >> 24) & 255;
    final r = (color >> 16) & 255;
    final g = (color >> 8) & 255;
    final b = color & 255;
    for (var y = 0; y < bitmap.height; y++) {
      for (var x = 0; x < bitmap.width; x++) {
        bitmap.setPixelRgba(x, y, r, g, b, a);
      }
    }
  }

  int _getPixel(List<Object?> args) {
    final bitmap = _bitmap(args, 0).image;
    final x = _int(args, 1) ?? 0;
    final y = _int(args, 2) ?? 0;
    _checkPixel(bitmap, x, y);
    final p = bitmap.getPixel(x, y);
    final r = p.r.toInt() & 255;
    final g = p.g.toInt() & 255;
    final b = p.b.toInt() & 255;
    final a = bitmap.numChannels >= 4 ? p.a.toInt() & 255 : 255;
    return (a << 24) | (r << 16) | (g << 8) | b;
  }

  void _setPixel(List<Object?> args) {
    final bitmap = _bitmap(args, 0).image;
    final x = _int(args, 1) ?? 0;
    final y = _int(args, 2) ?? 0;
    final color = _int(args, 3) ?? 0;
    _checkPixel(bitmap, x, y);
    bitmap.setPixelRgba(
      x,
      y,
      (color >> 16) & 255,
      (color >> 8) & 255,
      color & 255,
      (color >> 24) & 255,
    );
  }

  int _store(img.Image image) {
    final id = _nextId++;
    _bitmaps[id] = _AndroidBitmap(image);
    while (_bitmaps.length > _maxBitmaps) {
      _bitmaps.remove(_bitmaps.keys.first);
    }
    return id;
  }

  static int? _int(List<Object?> args, int index) {
    if (index >= args.length) return null;
    final value = args[index];
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    if (value is Map && value['__legado_javastring__'] == true) {
      return int.tryParse(value['_value']?.toString() ?? '');
    }
    return null;
  }

  static int? _num(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    if (value is Map) {
      if (value['__legado_javastring__'] == true) {
        return int.tryParse(value['_value']?.toString() ?? '');
      }
    }
    return null;
  }

  static _AndroidRect? _parseRect(Object? value) {
    if (value == null) return null;
    if (value is _AndroidRect) return value;
    if (value is Map) {
      return _AndroidRect(
        _num(value['left']) ?? 0,
        _num(value['top']) ?? 0,
        _num(value['right']) ?? 0,
        _num(value['bottom']) ?? 0,
      );
    }
    return null;
  }

  static List<int>? _toBytes(Object? value) {
    if (value == null) return null;
    if (value is Uint8List) return value;
    if (value is List) {
      final out = <int>[];
      for (final item in value) {
        if (item is! num) return null;
        out.add(item.toInt() & 255);
      }
      return out;
    }
    if (value is Map && value['__legado_javalist__'] == true) {
      return _toBytes(value['_items']);
    }
    return null;
  }
}

/// 单个位图对象。
class _AndroidBitmap {
  final img.Image image;

  _AndroidBitmap(this.image);
}

/// 矩形参数（Android `Rect` 结构）。
class _AndroidRect {
  final int left;
  final int top;
  final int right;
  final int bottom;

  const _AndroidRect(this.left, this.top, this.right, this.bottom);

  int get height => bottom - top;

  int get width => right - left;
}
