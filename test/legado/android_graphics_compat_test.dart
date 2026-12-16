import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:source_parser/legado/js/legado_js_host.dart';
import 'package:source_parser/legado/legado_source_engine.dart';
import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/legado/js/quickjs_js_runtime.dart';

import 'quickjs_test_helper.dart';

void main() {
  setUpAll(ensureQuickJsLibrary);

  LegadoQuickJsRuntime createRuntime() {
    final runtime = LegadoQuickJsRuntime(host: LegadoJsHost());
    addTearDown(runtime.dispose);
    return runtime;
  }

  List<int> rgbaAt(img.Image image, int x, int y) {
    final p = image.getPixel(x, y);
    return [
      p.r.toInt() & 255,
      p.g.toInt() & 255,
      p.b.toInt() & 255,
      image.numChannels >= 4 ? p.a.toInt() & 255 : 255,
    ];
  }

  test('BitmapFactory.decodeByteArray 与 getPixel/getWidth/getHeight', () {
    final source = img.Image(width: 4, height: 2, numChannels: 4);
    source.setPixelRgba(0, 0, 255, 0, 0, 255);
    source.setPixelRgba(1, 0, 0, 255, 0, 255);
    source.setPixelRgba(2, 0, 0, 0, 255, 255);
    source.setPixelRgba(3, 0, 255, 255, 255, 255);
    source.setPixelRgba(0, 1, 0, 0, 0, 255);
    source.setPixelRgba(1, 1, 128, 64, 32, 255);
    source.setPixelRgba(2, 1, 0, 0, 0, 0);
    source.setPixelRgba(3, 1, 0, 0, 0, 0);
    final png = img.encodePng(source);

    final runtime = createRuntime();
    final result = runtime.evaluate(
      r'''
(function(){
  var bmp = Packages.android.graphics.BitmapFactory.decodeByteArray(
    result, 0, result.length);
  if (!bmp) return null;
  var w = bmp.getWidth(), h = bmp.getHeight();
  var out = [w, h];
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var c = bmp.getPixel(x, y);
      out.push(c >> 16 & 255);
      out.push(c >> 8 & 255);
      out.push(c & 255);
      out.push(c >> 24 & 255);
    }
  }
  return out;
})()
''',
      {'result': png.toList()},
    );
    expect(
      result,
      [
        4,
        2,
        255,
        0,
        0,
        255,
        0,
        255,
        0,
        255,
        0,
        0,
        255,
        255,
        255,
        255,
        255,
        255,
        0,
        0,
        0,
        255,
        128,
        64,
        32,
        255,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
      ],
    );
  });

  test('BitmapFactory.decodeStream 从 ByteArrayInputStream 解码', () {
    final source = img.Image(width: 2, height: 3, numChannels: 4);
    source.setPixelRgba(1, 2, 10, 20, 30, 255);
    final png = img.encodePng(source);

    final runtime = createRuntime();
    final result = runtime.evaluate(
      r'''
(function(){
  var stream = new Packages.java.io.ByteArrayInputStream(result);
  var bmp = Packages.android.graphics.BitmapFactory.decodeStream(stream);
  if (!bmp) return null;
  var c = bmp.getPixel(1, 2);
  return [bmp.getWidth(), bmp.getHeight(), c >> 16 & 255, c >> 8 & 255, c & 255];
})()
''',
      {'result': png.toList()},
    );
    expect(result, [2, 3, 10, 20, 30]);
  });

  test('BitmapFactory 对非法数据返回 null', () {
    final runtime = createRuntime();
    final result = runtime.evaluate(
      r'''
(function(){
  return Packages.android.graphics.BitmapFactory.decodeByteArray(
    [1, 2, 3, 4], 0, 4);
})()
''',
      {},
    );
    expect(result, isNull);
  });

  test('Canvas.drawBitmap 按行列重排切片并压缩输出 PNG（禁漫天堂模式）', () {
    final source = img.Image(width: 2, height: 4, numChannels: 4);
    // 四行依次为红、绿、蓝、黄。
    for (var x = 0; x < 2; x++) {
      source.setPixelRgba(x, 0, 255, 0, 0, 255);
      source.setPixelRgba(x, 1, 0, 255, 0, 255);
      source.setPixelRgba(x, 2, 0, 0, 255, 255);
      source.setPixelRgba(x, 3, 255, 255, 0, 255);
    }
    final png = img.encodePng(source);

    final runtime = createRuntime();
    final raw = runtime.evaluate(
      r'''
(function(){
  var BF = Packages.android.graphics.BitmapFactory;
  var bmp = BF.decodeByteArray(result, 0, result.length);
  if (bmp == null) return null;
  var w = bmp.getWidth(), h = bmp.getHeight();
  var dst = Packages.android.graphics.Bitmap.createBitmap(
    w, h, Packages.android.graphics.Bitmap.Config.ARGB_8888);
  var cv = new Packages.android.graphics.Canvas(dst);
  var pt = new Packages.android.graphics.Paint();
  var n = 2, over = h % n, move = Math.floor(h / n);
  for (var ii = 0; ii < n; ii++) {
    var m2 = move, ys = h - move * (ii + 1) - over, yd = move * ii;
    if (ii === 0) { m2 += over; } else { yd += over; }
    if (ys < 0) ys = 0;
    if (ys + m2 > h) m2 = h - ys;
    if (yd < 0) yd = 0;
    if (yd + m2 > h) m2 = h - yd;
    cv.drawBitmap(
      bmp,
      new Packages.android.graphics.Rect(0, ys, w, ys + m2),
      new Packages.android.graphics.Rect(0, yd, w, yd + m2),
      pt);
  }
  var bos = new Packages.java.io.ByteArrayOutputStream();
  var ok = dst.compress(
    Packages.android.graphics.Bitmap.CompressFormat.PNG, 100, bos);
  return [ok, bos.toByteArray()];
})()
''',
      {'result': png.toList()},
    );
    expect(raw, isA<List>());
    final list = raw as List;
    expect(list[0], isTrue);
    final outputBytes =
        (list[1] as List).map((item) => (item as num).toInt() & 255).toList();
    final decoded = img.decodeImage(Uint8List.fromList(outputBytes));
    expect(decoded, isNotNull);
    expect(decoded!.width, 2);
    expect(decoded.height, 4);
    // 上半部分来自原图下半部分（蓝、黄），下半部分来自原图上半部分（红、绿）。
    expect(rgbaAt(decoded, 0, 0), [0, 0, 255, 255]);
    expect(rgbaAt(decoded, 0, 1), [255, 255, 0, 255]);
    expect(rgbaAt(decoded, 0, 2), [255, 0, 0, 255]);
    expect(rgbaAt(decoded, 0, 3), [0, 255, 0, 255]);
  });

  test('Canvas.drawBitmap 坐标重载、drawRect 与 JPEG 压缩', () {
    final source = img.Image(width: 2, height: 2, numChannels: 4);
    for (var y = 0; y < 2; y++) {
      for (var x = 0; x < 2; x++) {
        source.setPixelRgba(x, y, 255, 0, 0, 255);
      }
    }
    final png = img.encodePng(source);

    final runtime = createRuntime();
    final raw = runtime.evaluate(
      r'''
(function(){
  var bmp = Packages.android.graphics.BitmapFactory.decodeByteArray(
    result, 0, result.length);
  var dst = Packages.android.graphics.Bitmap.createBitmap(
    4, 4, Packages.android.graphics.Bitmap.Config.ARGB_8888);
  var cv = new Packages.android.graphics.Canvas(dst);
  var paint = new Packages.android.graphics.Paint();
  paint.setColor(0xff00ff00);
  paint.setAlpha(255);
  paint.setAntiAlias(true);
  paint.setStyle('FILL');
  cv.drawColor(0xff000000);
  cv.drawRect(new Packages.android.graphics.Rect(0, 0, 4, 2), paint);
  cv.drawBitmap(bmp, 1, 2, paint);
  var bos = new Packages.java.io.ByteArrayOutputStream();
  var ok = dst.compress(
    Packages.android.graphics.Bitmap.CompressFormat.JPEG, 90, bos);
  var bytes = bos.toByteArray();
  return [ok, bytes.length > 0, bytes[0], bytes[1], dst.getWidth(), dst.getHeight()];
})()
''',
      {'result': png.toList()},
    );
    expect(raw, [true, true, 0xff, 0xd8, 4, 4]);
  });

  test('Bitmap copy/recycle/isRecycled 与 setPixel 兼容', () {
    final runtime = createRuntime();
    final result = runtime.evaluate(
      r'''
(function(){
  var bmp = Packages.android.graphics.Bitmap.createBitmap(
    2, 2, Packages.android.graphics.Bitmap.Config.ARGB_8888);
  bmp.setPixel(0, 0, 0xffff0000);
  var c = bmp.getPixel(0, 0);
  var copy = bmp.copy(Packages.android.graphics.Bitmap.Config.ARGB_8888, true);
  var cp = copy.getPixel(0, 0);
  copy.recycle();
  var recycled = copy.isRecycled();
  bmp.recycle();
  return [
    c >> 16 & 255, c >> 8 & 255, c & 255,
    cp >> 16 & 255, cp >> 8 & 255, cp & 255,
    recycled, bmp.isRecycled()
  ];
})()
''',
      {},
    );
    expect(result, [255, 0, 0, 255, 0, 0, true, true]);
  });

  test('引擎 ruleContent.imageDecode 使用字节数组与 src 解码正文图片', () async {
    final sourceImage = img.Image(width: 2, height: 4, numChannels: 4);
    for (var x = 0; x < 2; x++) {
      sourceImage.setPixelRgba(x, 0, 255, 0, 0, 255);
      sourceImage.setPixelRgba(x, 1, 0, 255, 0, 255);
      sourceImage.setPixelRgba(x, 2, 0, 0, 255, 255);
      sourceImage.setPixelRgba(x, 3, 255, 255, 0, 255);
    }
    final png = img.encodePng(sourceImage).toList();
    final script = r'''
(function(){
  var U = String(src || '');
  if (U.indexOf('/media/photos/') < 0) return result;
  var BF = Packages.android.graphics.BitmapFactory;
  var bmp = BF.decodeByteArray(result, 0, result.length);
  if (bmp == null) return result;
  var w = bmp.getWidth(), h = bmp.getHeight();
  var dst = Packages.android.graphics.Bitmap.createBitmap(
    w, h, Packages.android.graphics.Bitmap.Config.ARGB_8888);
  var cv = new Packages.android.graphics.Canvas(dst);
  var pt = new Packages.android.graphics.Paint();
  var n = 2, over = h % n, move = Math.floor(h / n);
  for (var ii = 0; ii < n; ii++) {
    var m2 = move, ys = h - move * (ii + 1) - over, yd = move * ii;
    if (ii === 0) { m2 += over; } else { yd += over; }
    cv.drawBitmap(
      bmp,
      new Packages.android.graphics.Rect(0, ys, w, ys + m2),
      new Packages.android.graphics.Rect(0, yd, w, yd + m2),
      pt);
  }
  var bos = new Packages.java.io.ByteArrayOutputStream();
  dst.compress(Packages.android.graphics.Bitmap.CompressFormat.PNG, 100, bos);
  return bos.toByteArray();
})()
''';
    final source = LegadoBookSource(
      bookSourceUrl: 'https://manga.example',
      ruleContent: LegadoContentRule({'imageDecode': script}),
    );
    expect(source.ruleContent.imageDecode, script);
    final engine = LegadoSourceEngine.instance;
    final runtime = createRuntime();
    final decodedBytes = await engine.decodeContentImage(
      source,
      'https://manga.example/media/photos/220980/1.png',
      png,
      jsRuntime: runtime,
    );
    final decoded = img.decodeImage(decodedBytes);
    expect(decoded, isNotNull);
    expect(rgbaAt(decoded!, 0, 0), [0, 0, 255, 255]);
    expect(rgbaAt(decoded, 0, 1), [255, 255, 0, 255]);
    expect(rgbaAt(decoded, 0, 2), [255, 0, 0, 255]);
    expect(rgbaAt(decoded, 0, 3), [0, 255, 0, 255]);
  });
}
