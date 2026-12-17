import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart';

/// 响应字节的编码探测与解码，对应 Legado 的 `ResponseBody.text()`。
class LegadoCharsetDetector {
  static final _contentTypeCharset = RegExp(
    r'charset\s*=\s*["'
    "'"
    r']?([\w\-]+)',
    caseSensitive: false,
  );

  static final _metaCharset = RegExp(
    r'''<meta[^>]+charset\s*=\s*["']?\s*([\w\-]+)''',
    caseSensitive: false,
  );

  static final _metaContentCharset = RegExp(
    r'''content\s*=\s*["'][^"']*charset\s*=\s*([\w\-]+)''',
    caseSensitive: false,
  );

  static final _xmlEncoding = RegExp(
    r'''<\?xml[^>]+encoding\s*=\s*["']([\w\-]+)["']''',
    caseSensitive: false,
  );

  LegadoCharsetDetector._();

  /// 从 Content-Type 头中提取 charset。
  static String? charsetFromContentType(String? contentType) {
    if (contentType == null || contentType.isEmpty) return null;
    final match = _contentTypeCharset.firstMatch(contentType);
    return match?.group(1)?.trim();
  }

  /// 将字节解码为字符串。
  ///
  /// 优先级：BOM → 显式 charset 选项 → Content-Type → 内容 meta/XML 声明 →
  /// 严格 UTF-8 → GBK → latin1。
  static String decode(
    List<int> bytes, {
    String? explicitCharset,
    String? contentType,
  }) {
    if (bytes.isEmpty) return '';
    var data = bytes;

    // UTF-8 BOM
    if (data.length >= 3 &&
        data[0] == 0xEF &&
        data[1] == 0xBB &&
        data[2] == 0xBF) {
      data = data.sublist(3);
    }
    // UTF-16 BOM
    if (data.length >= 2) {
      final b0 = data[0];
      final b1 = data[1];
      if (b0 == 0xFF && b1 == 0xFE) {
        return _decodeUtf16(data.sublist(2), littleEndian: true);
      }
      if (b0 == 0xFE && b1 == 0xFF) {
        return _decodeUtf16(data.sublist(2), littleEndian: false);
      }
    }

    String? detected;
    if (explicitCharset != null && explicitCharset.trim().isNotEmpty) {
      detected = explicitCharset;
    } else {
      detected = charsetFromContentType(contentType);
    }
    detected ??= _detectFromContent(data);

    if (detected != null) {
      return _decodeWith(_encodingOf(detected), data);
    }

    try {
      return utf8.decode(data);
    } on FormatException {
      try {
        return gbk.decode(data);
      } catch (_) {
        return latin1.decode(data);
      }
    }
  }

  /// 将字符串按指定编码编码为字节。
  static List<int> encode(String value, String? charsetName) {
    if (charsetName == null || charsetName.trim().isEmpty) {
      return utf8.encode(value);
    }
    return _encodingOf(charsetName).encode(value);
  }

  static String _decodeUtf16(List<int> bytes, {required bool littleEndian}) {
    final data = ByteData.sublistView(Uint8List.fromList(bytes));
    final codeUnits = <int>[];
    for (var i = 0; i + 1 < data.lengthInBytes; i += 2) {
      codeUnits.add(
        littleEndian
            ? data.getUint16(i, Endian.little)
            : data.getUint16(i, Endian.big),
      );
    }
    return String.fromCharCodes(codeUnits);
  }

  static String _decodeWith(Encoding encoding, List<int> data) {
    try {
      return encoding.decode(data);
    } catch (_) {
      return latin1.decode(data);
    }
  }

  static String? _detectFromContent(List<int> data) {
    final prefixLength = data.length < 4096 ? data.length : 4096;
    final prefix = latin1.decode(data.sublist(0, prefixLength));
    final lower = prefix.toLowerCase();
    if (lower.contains('<meta')) {
      final meta = _metaCharset.firstMatch(prefix);
      if (meta != null) return meta.group(1);
      final contentMeta = _metaContentCharset.firstMatch(prefix);
      if (contentMeta != null) return contentMeta.group(1);
    }
    if (lower.trimLeft().startsWith('<?xml')) {
      final xml = _xmlEncoding.firstMatch(prefix);
      if (xml != null) return xml.group(1);
    }
    return null;
  }

  static Encoding _encodingOf(String name, [Encoding fallback = utf8]) {
    final normalized = name
        .trim()
        .toLowerCase()
        .replaceAll('"', '')
        .replaceAll("'", '');
    if (normalized == 'utf8' || normalized == 'utf-8') return utf8;
    if (normalized == 'us-ascii' || normalized == 'ascii') return ascii;
    return Charset.getByName(normalized, fallback) ?? fallback;
  }
}
