import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:source_parser/legado/flow/legado_flow_runner.dart';
import 'package:source_parser/legado/js/legado_js_crypto.dart';
import 'package:source_parser/legado/legado_source_engine.dart';
import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/legado/net/legado_http_client.dart';

import 'corpus/replay_harness.dart';
import 'quickjs_test_helper.dart';

void main() {
  setUpAll(ensureQuickJsLibrary);

  final engine = LegadoSourceEngine.instance;

  // 含 PNG 魔数的测试图片字节。
  final pngBytes = <int>[
    0x89,
    0x50,
    0x4e,
    0x47,
    0x0d,
    0x0a,
    0x1a,
    0x0a,
    0x00,
    0x00,
    0x00,
    0x0d,
    0x49,
    0x48,
    0x44,
    0x52,
    0x01,
    0x02,
    0x03,
    0x04,
    0x05,
    0x06,
    0x07,
    0x08,
    0x09,
    0x0a,
    0x0b,
    0x0c,
    0x0d,
    0x0e,
    0x0f,
    0x10,
  ];

  List<int> encryptPng() {
    return LegadoJsCrypto.cipherTransform(
      transformation: 'AES/CBC/PKCS5Padding',
      encrypt: true,
      key: utf8.encode('f5d965df75336270'),
      iv: utf8.encode('97b60394abc2fbe1'),
      input: pngBytes,
    );
  }

  void useReplayClient(List<ReplayRoute> routes) {
    final adapter = ReplayHttpAdapter(routes);
    final dio = Dio(
      BaseOptions(
        responseType: ResponseType.bytes,
        validateStatus: (_) => true,
      ),
    );
    dio.httpClientAdapter = adapter;
    engine.httpClient = LegadoHttpClient(
      dio: dio,
      cookieStore: engine.cookieStore,
      cacheDuration: Duration.zero,
    );
  }

  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('legado_cover_');
    engine.configureStorage(tempDir);
  });

  tearDown(() {
    engine.resetCoverState();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('coverDecodeJs 可通过 InputStream 读取并 AES 解密', () async {
    final encrypted = encryptPng();
    useReplayClient([
      ReplayRoute(
        path: '/cover.png',
        bytes: encrypted,
        headers: const {
          'content-type': ['image/png'],
        },
      ),
    ]);
    final source = LegadoBookSource(
      bookSourceUrl: 'https://cover.example',
      coverDecodeJs: r'''(function(){
var stream = false;
try {
  if (result instanceof Packages.java.io.InputStream) stream = true;
} catch (e0) {}
if (!stream && result && typeof result.read === 'function') stream = true;
var bytes = result;
if (stream) {
  var out = new Packages.java.io.ByteArrayOutputStream();
  var b;
  while ((b = result.read()) != -1) { out.write(b); }
  bytes = out.toByteArray();
}
var keyBytes = java.strToBytes('f5d965df75336270', 'UTF-8');
var ivBytes = java.strToBytes('97b60394abc2fbe1', 'UTF-8');
var dec = java.createSymmetricCrypto('AES/CBC/PKCS5Padding', keyBytes, ivBytes).decrypt(bytes);
if (dec && dec.length > 4 &&
    (dec[0] & 0xff) === 0x89 && (dec[1] & 0xff) === 0x50) {
  return Packages.java.util.Arrays.copyOf(dec, 6);
}
return null;
})()
''',
    );
    engine.registerCoverSource('https://cover.example/cover.png', source);
    expect(engine.hasCoverDecoder('https://cover.example/cover.png'), isTrue);

    final decoded = await engine.loadCoverBytes(
      'https://cover.example/cover.png',
    );
    expect(decoded, isNotNull);
    expect(decoded!.toList(), pngBytes.sublist(0, 6));
  });

  test('coverDecodeJs 可按缓冲区循环读取 InputStream 并返回 byte[]', () async {
    useReplayClient([
      ReplayRoute(
        path: '/buffered.png',
        bytes: pngBytes,
        headers: const {
          'content-type': ['image/png'],
        },
      ),
    ]);
    final source = LegadoBookSource(
      bookSourceUrl: 'https://cover.example',
      coverDecodeJs: r'''(function(){
var baos = new Packages.java.io.ByteArrayOutputStream();
var buf = new Packages.java.lang.String('0000000000000000').getBytes();
var n = result.read(buf);
while (n > 0) {
  baos.write(buf, 0, n);
  n = result.read(buf);
}
return baos.toByteArray();
})()
''',
    );
    final bytes = await engine.fetchCoverBytes(
      source,
      'https://cover.example/buffered.png',
    );
    expect(bytes, isNotNull);
    expect(bytes!.toList(), pngBytes);
  });

  test('coverDecodeJs 可通过 src 与 URL.openStream 获取二进制兜底数据', () async {
    useReplayClient([
      ReplayRoute(
        path: '/src.png',
        bytes: pngBytes,
        headers: const {
          'content-type': ['image/png'],
        },
      ),
    ]);
    final source = LegadoBookSource(
      bookSourceUrl: 'https://cover.example',
      coverDecodeJs: r'''(function(){
var ins = new Packages.java.net.URL(String(src)).openStream();
var out = new Packages.java.io.ByteArrayOutputStream();
var buf = new Packages.java.lang.String('0000000000000000').getBytes();
var n = ins.read(buf);
while (n > 0) {
  out.write(buf, 0, n);
  n = ins.read(buf);
}
ins.close();
return out.toByteArray();
})()
''',
    );
    final bytes = await engine.fetchCoverBytes(
      source,
      'https://cover.example/src.png',
    );
    expect(bytes, isNotNull);
    expect(bytes!.toList(), pngBytes);
  });

  test('coverDecodeJs 返回 null 时回退为原始下载字节', () async {
    useReplayClient([
      ReplayRoute(
        path: '/raw.png',
        bytes: pngBytes,
        headers: const {
          'content-type': ['image/png'],
        },
      ),
    ]);
    final source = LegadoBookSource(
      bookSourceUrl: 'https://cover.example',
      coverDecodeJs: '(function(){ return null; })()',
    );
    final bytes = await engine.fetchCoverBytes(
      source,
      'https://cover.example/raw.png',
    );
    expect(bytes, isNotNull);
    expect(bytes!.toList(), pngBytes);
  });

  test('封面解密结果按 URL 缓存且可强制重新获取', () async {
    final adapter = ReplayHttpAdapter([
      ReplayRoute(
        path: '/cached.png',
        bytes: pngBytes,
        headers: const {
          'content-type': ['image/png'],
        },
      ),
    ]);
    final dio = Dio(
      BaseOptions(
        responseType: ResponseType.bytes,
        validateStatus: (_) => true,
      ),
    );
    dio.httpClientAdapter = adapter;
    engine.httpClient = LegadoHttpClient(
      dio: dio,
      cookieStore: engine.cookieStore,
      cacheDuration: Duration.zero,
    );
    final source = LegadoBookSource(
      bookSourceUrl: 'https://cover.example',
      coverDecodeJs: r'''(function(){
var out = new Packages.java.io.ByteArrayOutputStream();
var b;
while ((b = result.read()) != -1) { out.write(b); }
return out.toByteArray();
})()''',
    );
    engine.registerCoverSource('https://cover.example/cached.png', source);
    final first = await engine.loadCoverBytes(
      'https://cover.example/cached.png',
    );
    expect(first, isNotNull);
    expect(adapter.requests.length, 1);
    final second = await engine.loadCoverBytes(
      'https://cover.example/cached.png',
    );
    expect(second, isNotNull);
    expect(adapter.requests.length, 1);
    final refreshed = await engine.loadCoverBytes(
      'https://cover.example/cached.png',
      reacquire: true,
    );
    expect(refreshed, isNotNull);
    expect(adapter.requests.length, 2);
  });

  test('搜索解析封面时自动登记 coverDecodeJs 解密书源', () async {
    final encrypted = encryptPng();
    useReplayClient([
      ReplayRoute(
        path: '/search',
        headers: const {
          'content-type': ['text/html; charset=utf-8'],
        },
        bytes: utf8.encode(
          '<ul><li><a href="/book/1">测试书</a>'
          '<img src="/cover.png"></li></ul>',
        ),
      ),
      ReplayRoute(
        path: '/cover.png',
        bytes: encrypted,
        headers: const {
          'content-type': ['image/png'],
        },
      ),
    ]);
    final source = LegadoBookSource(
      bookSourceUrl: 'https://cover.example',
      searchUrl: '/search?q={{key}}',
      coverDecodeJs: r'''(function(){
var out = new Packages.java.io.ByteArrayOutputStream();
var b;
while ((b = result.read()) != -1) { out.write(b); }
var bytes = out.toByteArray();
var keyBytes = java.strToBytes('f5d965df75336270', 'UTF-8');
var ivBytes = java.strToBytes('97b60394abc2fbe1', 'UTF-8');
var dec = java.createSymmetricCrypto('AES/CBC/PKCS5Padding', keyBytes, ivBytes).decrypt(bytes);
if (dec && dec.length > 4) {
  return Packages.java.util.Arrays.copyOf(dec, 6);
}
return null;
})()
''',
      ruleSearch: LegadoSearchRule({
        'bookList': 'li',
        'name': 'a@text',
        'bookUrl': 'a@href',
        'coverUrl': 'img@src',
      }),
    );
    final runner = LegadoFlowRunner(engine: engine, source: source);
    final books = await runner.search('测试');
    expect(books, hasLength(1));
    expect(books.first.cover, 'https://cover.example/cover.png');
    expect(engine.hasCoverDecoder(books.first.cover), isTrue);
    final decoded = await engine.loadCoverBytes(books.first.cover);
    expect(decoded, isNotNull);
    expect(decoded!.toList(), pngBytes.sublist(0, 6));
  });

  test('书源 coverDecodeJs 字段导入导出不丢失', () {
    final json = <String, dynamic>{
      'bookSourceUrl': 'https://cover.example',
      'bookSourceName': '封面加密源',
      'coverDecodeJs': 'return result;',
    };
    final source = LegadoBookSource.fromJson(json);
    expect(source.coverDecodeJs, 'return result;');
    expect(source.extra.containsKey('coverDecodeJs'), isFalse);
    final exported = source.toJson();
    expect(exported['coverDecodeJs'], 'return result;');
  });
}
