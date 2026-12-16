import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:pointycastle/export.dart';
import 'package:source_parser/legado/net/charset_detector.dart';
import 'package:source_parser/legado/net/url_utils.dart';

/// Legado JS `java.*` 提供的编码、摘要与加解密工具。
///
/// 对应 Legado 的 `JsEncodeUtils` / `JsExtensions` 中与平台无关的部分。
class LegadoJsCrypto {
  static final _hexPattern = RegExp(r'^[0-9a-fA-F]+$');

  static final _paramPattern = RegExp(r'\s*,\s*(?=\{)');
  static final _nbspPattern = RegExp(r'(&nbsp;)+');
  static final _espPattern = RegExp(r'(&ensp;|&emsp;)');
  static final _noPrintPattern = RegExp(r'(&thinsp;|&zwnj;|&zwj;| |‌|‍)');
  static final _wrapHtmlPattern =
      RegExp(r'</?(?:div|p|br|hr|h\d|article|dd|dl)[^>]*>');
  static final _commentPattern = RegExp(r'<!--[^>]*-->');
  static final _notImgHtmlPattern =
      RegExp(r'</?(?!img)[a-zA-Z]+(?=[ >])[^<>]*>');
  static final _indent1Pattern = RegExp(r'\s*\n+\s*');
  static final _indent2Pattern = RegExp(r'^[\n\s]+');
  static final _lastWhitespacePattern = RegExp(r'[\n\s]+$');
  static final _imagePattern = RegExp(
    r'''<img[^>]*\ssrc\s*=\s*['"]([^'"{>]*\{(?:[^{}]|\{[^}>]+\})+\})['"][^>]*>|<img[^>]*\sdata-(?:src|original|srcset)\s*=\s*['"]([^'">]+)['"][^>]*>|<img[^>]*\ssrc\s*=\s*"([^">]+)"[^>]*>|<img[^>]*\s(?:data-[^=>]*|src)=\s*['"]([^'">]*)['"][^>]*>''',
    caseSensitive: false,
  );
  LegadoJsCrypto._();

  static String base64Decode(String input, {String? charset}) {
    final bytes = decodeBase64(input);
    if (charset != null && charset.trim().isNotEmpty) {
      return LegadoCharsetDetector.decode(bytes, explicitCharset: charset);
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  static String base64Encode(String input, {int flags = 2}) {
    final bytes = utf8.encode(input);
    var encoded =
        (flags & 8) != 0 ? base64Url.encode(bytes) : base64.encode(bytes);
    if ((flags & 1) != 0) {
      encoded = encoded.replaceAll('=', '');
    }
    return encoded;
  }

  static String bytesToStr(Object? bytes, {String? charset}) {
    final data = toBytes(bytes);
    if (charset != null && charset.trim().isNotEmpty) {
      return LegadoCharsetDetector.decode(data, explicitCharset: charset);
    }
    return utf8.decode(data, allowMalformed: true);
  }

  /// 自动识别 Hex / Base64 输入并解码（对应 `SecureUtil.decode`）。
  static List<int> decodeAuto(Object? data) {
    if (data is List) return toBytes(data);
    final input = (data ?? '').toString().trim();
    if (input.isEmpty) return const [];
    if (input.length % 2 == 0 && _hexPattern.hasMatch(input)) {
      return hexDecodeToBytes(input);
    }
    return decodeBase64(input);
  }

  static List<int> decodeBase64(String input) {
    var normalized = input.replaceAll(RegExp(r'\s+'), '');
    if (normalized.isEmpty) return const [];
    normalized = normalized.replaceAll('-', '+').replaceAll('_', '/');
    final remainder = normalized.length % 4;
    if (remainder != 0) {
      normalized =
          normalized.padRight(normalized.length + (4 - remainder), '=');
    }
    return base64.decode(normalized);
  }

  static List<int> decodeBase64ToBytes(String input, {int flags = 0}) {
    return decodeBase64(input);
  }

  static String digestBase64(String data, String algorithm) {
    final spec = _digestAlgorithm(algorithm);
    final digest = spec.hash.convert(utf8.encode(data));
    return base64.encode(digest.bytes);
  }

  static String digestHex(String data, String algorithm) {
    final spec = _digestAlgorithm(algorithm);
    return spec.hash.convert(utf8.encode(data)).toString();
  }

  static List<int> cipherTransform({
    required String transformation,
    required bool encrypt,
    required List<int> key,
    List<int>? iv,
    required List<int> input,
    int? tagBits,
    List<int>? aad,
  }) {
    final parts = transformation.split('/');
    final algorithm = parts.first.trim().toUpperCase();
    final mode = parts.length > 1 ? parts[1].trim().toUpperCase() : 'ECB';
    final inputBytes = Uint8List.fromList(input);
    final keyBytes = Uint8List.fromList(key);
    if (mode == 'GCM') {
      final cipher = GCMBlockCipher(_blockEngine(algorithm));
      final parameters = AEADParameters(
        KeyParameter(keyBytes),
        tagBits ?? 128,
        Uint8List.fromList(iv ?? const []),
        Uint8List.fromList(aad ?? const []),
      );
      cipher.init(encrypt, parameters);
      return cipher.process(inputBytes).toList();
    }
    if (mode == 'CTR') {
      final cipher = CTRStreamCipher(_blockEngine(algorithm));
      final ivBytes = Uint8List.fromList(iv ?? const []);
      if (ivBytes.isEmpty) {
        throw ArgumentError('CTR 模式缺少 IV');
      }
      cipher.init(
        encrypt,
        ParametersWithIV<KeyParameter>(KeyParameter(keyBytes), ivBytes),
      );
      final output = Uint8List(inputBytes.length);
      if (inputBytes.isNotEmpty) {
        cipher.processBytes(inputBytes, 0, inputBytes.length, output, 0);
      }
      return output.toList();
    }
    if (mode == 'CBC' || mode == 'ECB') {
      return symmetricTransform(
        encrypt: encrypt,
        transformation: transformation,
        key: key,
        iv: iv,
        input: input,
      );
    }
    throw ArgumentError('暂不支持的加密模式: $mode');
  }

  static List<int> digestBytes(String algorithm, List<int> data) {
    final spec = _digestAlgorithm(algorithm);
    return spec.hash.convert(data).bytes;
  }

  static List<int> gzipCompress(List<int> data) => gzip.encode(data);

  static List<int> gzipDecompress(List<int> data) => gzip.decode(data);

  static List<int> hmacBytes(
    String algorithm,
    List<int> key,
    List<int> data,
  ) {
    final spec = _digestAlgorithm(algorithm);
    return crypto.Hmac(spec.hash, key).convert(data).bytes;
  }

  static List<int> inflateBytes(List<int> data) {
    try {
      return ZLibDecoder(raw: true).convert(data);
    } catch (_) {
      try {
        return ZLibDecoder().convert(data);
      } catch (_) {
        return gzip.decode(data);
      }
    }
  }

  static List<int> randomBytes(int length) {
    final count = length < 0 ? 0 : length;
    final random = Random.secure();
    return List<int>.generate(count, (_) => random.nextInt(256));
  }

  /// RSA 非对称加解密（对应 `java.createAsymmetricCrypto`）。
  ///
  /// 支持 `RSA/ECB/PKCS1Padding` 与 `RSA/ECB/NoPadding`，密钥支持
  /// PKCS#1 / PKCS#8 私钥与 PKCS#1 / X.509 公钥（可带 PEM 标记）。
  static List<int> rsaTransform({
    required String transformation,
    required bool encrypt,
    required List<int> key,
    required List<int> input,
  }) {
    final upper = transformation.toUpperCase();
    if (upper.contains('OAEP')) {
      throw ArgumentError('暂不支持的 RSA 填充模式: $transformation');
    }
    final noPadding = upper.contains('NOPADDING');
    final keyParts = _parseRsaKey(key);
    final modulus = keyParts.modulus;
    final keyLength = (modulus.bitLength + 7) ~/ 8;
    if (encrypt) {
      final exponent = keyParts.publicExponent ?? keyParts.privateExponent;
      if (exponent == null) throw ArgumentError('RSA 密钥缺少指数');
      final block = noPadding ? input : _rsaPkcs1Pad(input, keyLength);
      final value = _bytesToBigInt(block).modPow(exponent, modulus);
      return _bigIntToBytes(value, keyLength);
    }
    final exponent = keyParts.privateExponent ?? keyParts.publicExponent;
    if (exponent == null) throw ArgumentError('RSA 密钥缺少指数');
    final value = _bytesToBigInt(input).modPow(exponent, modulus);
    final block = _bigIntToBytes(value, keyLength);
    return noPadding ? block : _rsaPkcs1Unpad(block);
  }

  static _RsaKeyParts _parseRsaKey(List<int> rawBytes) {
    var bytes = Uint8List.fromList(rawBytes);
    final text = utf8.decode(bytes, allowMalformed: true).trim();
    if (text.startsWith('-----BEGIN')) {
      final body = text
          .split(RegExp(r'\r?\n'))
          .where((line) => !line.startsWith('-----'))
          .join()
          .replaceAll(RegExp(r'\s+'), '');
      bytes = Uint8List.fromList(base64.decode(body));
    }
    final top = _DerReader(bytes).readElement();
    if (top.tag != 0x30) throw ArgumentError('无效的 RSA 密钥');
    final children = _DerReader(top.value).readAll();
    if (children.isEmpty) throw ArgumentError('无效的 RSA 密钥');
    if (children.length >= 3 &&
        children[1].tag == 0x30 &&
        children[2].tag == 0x04) {
      final inner = _DerReader(children[2].value).readElement();
      if (inner.tag != 0x30) throw ArgumentError('无效的 RSA 私钥');
      return _parseRsaPrivateParts(
        _DerReader(inner.value).readAll(),
      );
    }
    if (children.length >= 2 &&
        children[0].tag == 0x30 &&
        children[1].tag == 0x03) {
      final bitString = children[1].value;
      final innerBytes =
          bitString.length > 1 ? bitString.sublist(1) : bitString;
      final inner = _DerReader(Uint8List.fromList(innerBytes)).readElement();
      if (inner.tag != 0x30) throw ArgumentError('无效的 RSA 公钥');
      return _parseRsaPublicParts(_DerReader(inner.value).readAll());
    }
    if (children.length >= 9 && children.every((item) => item.tag == 0x02)) {
      return _parseRsaPrivateParts(children);
    }
    if (children.length >= 2 &&
        children[0].tag == 0x02 &&
        children[1].tag == 0x02) {
      return _parseRsaPublicParts(children);
    }
    throw ArgumentError('无法识别的 RSA 密钥格式');
  }

  static _RsaKeyParts _parseRsaPrivateParts(List<_DerElement> parts) {
    if (parts.length < 9) throw ArgumentError('无效的 RSA 私钥');
    return _RsaKeyParts(
      modulus: _bytesToBigInt(parts[1].value),
      publicExponent: _bytesToBigInt(parts[2].value),
      privateExponent: _bytesToBigInt(parts[3].value),
    );
  }

  static _RsaKeyParts _parseRsaPublicParts(List<_DerElement> parts) {
    if (parts.length < 2) throw ArgumentError('无效的 RSA 公钥');
    return _RsaKeyParts(
      modulus: _bytesToBigInt(parts[0].value),
      publicExponent: _bytesToBigInt(parts[1].value),
    );
  }

  static BigInt _bytesToBigInt(List<int> bytes) {
    var value = BigInt.zero;
    for (final byte in bytes) {
      value = (value << 8) | BigInt.from(byte & 0xFF);
    }
    return value;
  }

  static Uint8List _bigIntToBytes(BigInt value, int length) {
    final output = Uint8List(length);
    var current = value;
    for (var i = length - 1; i >= 0; i--) {
      output[i] = (current & BigInt.from(0xFF)).toInt();
      current >>= 8;
    }
    return output;
  }

  static Uint8List _rsaPkcs1Pad(List<int> input, int keyLength) {
    if (input.length > keyLength - 11) {
      throw ArgumentError('RSA 待加密数据过长');
    }
    final output = Uint8List(keyLength);
    output[0] = 0;
    output[1] = 2;
    final random = Random.secure();
    final paddingLength = keyLength - input.length - 3;
    for (var i = 0; i < paddingLength; i++) {
      var byte = 0;
      while (byte == 0) {
        byte = random.nextInt(256);
      }
      output[2 + i] = byte;
    }
    output[2 + paddingLength] = 0;
    output.setRange(3 + paddingLength, keyLength, input);
    return output;
  }

  static List<int> _rsaPkcs1Unpad(List<int> block) {
    if (block.length < 11 || block[0] != 0 || block[1] != 2) {
      throw StateError('RSA 解密失败：填充无效');
    }
    var index = 2;
    while (index < block.length && block[index] != 0) {
      index++;
    }
    if (index < 10 || index >= block.length) {
      throw StateError('RSA 解密失败：填充无效');
    }
    return block.sublist(index + 1);
  }

  /// 等价于 Java `URLEncoder.encode(str, enc)`：空格编码为 `+`。
  static String encodeURI(String input, {String? encoding}) {
    final bytes = LegadoCharsetDetector.encode(input, encoding);
    final buffer = StringBuffer();
    for (final byte in bytes) {
      final char = byte == 0x20
          ? '+'
          : ((byte >= 0x30 && byte <= 0x39) ||
                  (byte >= 0x41 && byte <= 0x5A) ||
                  (byte >= 0x61 && byte <= 0x7A) ||
                  byte == 0x2D ||
                  byte == 0x5F ||
                  byte == 0x2E ||
                  byte == 0x2A)
              ? String.fromCharCode(byte)
              : '%${byte.toRadixString(16).toUpperCase().padLeft(2, '0')}';
      buffer.write(char);
    }
    return buffer.toString();
  }

  static List<int> hexDecodeToBytes(String hex) {
    final clean = hex.replaceAll(RegExp(r'\s+'), '');
    final result = <int>[];
    for (var i = 0; i + 1 < clean.length; i += 2) {
      result.add(int.parse(clean.substring(i, i + 2), radix: 16));
    }
    return result;
  }

  static String hexDecodeToString(String hex) {
    return utf8.decode(hexDecodeToBytes(hex), allowMalformed: true);
  }

  static String hexEncode(String input) {
    final bytes = utf8.encode(input);
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  static String hmacBase64(String data, String algorithm, String key) {
    final spec = _digestAlgorithm(algorithm);
    final mac = crypto.Hmac(spec.hash, utf8.encode(key));
    return base64.encode(mac.convert(utf8.encode(data)).bytes);
  }

  static String hmacHex(String data, String algorithm, String key) {
    final spec = _digestAlgorithm(algorithm);
    final mac = crypto.Hmac(spec.hash, utf8.encode(key));
    return mac.convert(utf8.encode(data)).toString();
  }

  static String htmlFormat(String html, {String? redirectUrl}) {
    var text = html
        .replaceAll(r'\r\n', '\n')
        .replaceAll(r'\n', '\n')
        .replaceAll(r'\r', '\n');
    text = text
        .replaceAll(_nbspPattern, ' ')
        .replaceAll(_espPattern, ' ')
        .replaceAll(_noPrintPattern, '')
        .replaceAll(_wrapHtmlPattern, '\n')
        .replaceAll(_commentPattern, '')
        .replaceAll(_notImgHtmlPattern, '')
        .replaceAll(_indent1Pattern, '\n　　')
        .replaceAll(_indent2Pattern, '　　')
        .replaceAll(_lastWhitespacePattern, '');
    final buffer = StringBuffer();
    var appendPos = 0;
    for (final match in _imagePattern.allMatches(text)) {
      var param = '';
      String url;
      final curly = match.group(1);
      if (curly != null) {
        final comma = _paramPattern.firstMatch(curly);
        if (comma != null) {
          param = ',${curly.substring(comma.end)}';
          url = curly.substring(0, comma.start);
        } else {
          url = curly;
        }
      } else {
        url = match.group(2) ?? match.group(3) ?? match.group(4) ?? '';
      }
      final absolute = LegadoUrlUtils.absoluteUrl(redirectUrl ?? '', url);
      buffer.write(text.substring(appendPos, match.start));
      buffer.write('<img src="$absolute$param">');
      appendPos = match.end;
    }
    if (appendPos < text.length) {
      buffer.write(text.substring(appendPos));
    }
    return buffer.toString();
  }

  static String md5Encode(String input) {
    return crypto.md5.convert(utf8.encode(input)).toString();
  }

  static String md5Encode16(String input) {
    final hash = md5Encode(input);
    return hash.length >= 24 ? hash.substring(8, 24) : hash;
  }

  static String randomUUID() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0F) | 0x40;
    bytes[8] = (bytes[8] & 0x3F) | 0x80;
    final hex = _bytesToHex(bytes);
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }

  static List<int> strToBytes(String input, {String? charset}) {
    return LegadoCharsetDetector.encode(input, charset);
  }

  static List<int> symmetricDecryptBytes({
    required String transformation,
    required Object? key,
    Object? iv,
    required Object? data,
  }) {
    return symmetricTransform(
      encrypt: false,
      transformation: transformation,
      key: key,
      iv: iv,
      input: decodeAuto(data),
    );
  }

  static String symmetricDecryptString({
    required String transformation,
    required Object? key,
    Object? iv,
    required Object? data,
  }) {
    final bytes = symmetricDecryptBytes(
      transformation: transformation,
      key: key,
      iv: iv,
      data: data,
    );
    return utf8.decode(bytes, allowMalformed: true);
  }

  static String symmetricEncryptBase64({
    required String transformation,
    required Object? key,
    Object? iv,
    required String data,
  }) {
    final bytes = symmetricTransform(
      encrypt: true,
      transformation: transformation,
      key: key,
      iv: iv,
      input: utf8.encode(data),
    );
    return base64.encode(bytes);
  }

  static List<int> symmetricEncryptBytes({
    required String transformation,
    required Object? key,
    Object? iv,
    required String data,
  }) {
    return symmetricTransform(
      encrypt: true,
      transformation: transformation,
      key: key,
      iv: iv,
      input: utf8.encode(data),
    );
  }

  // ---------------------------------------------------------------------------
  // 对称加密（AES / DES / 3DES），对应 Hutool SymmetricCrypto
  // ---------------------------------------------------------------------------

  static String symmetricEncryptHex({
    required String transformation,
    required Object? key,
    Object? iv,
    required String data,
  }) {
    final bytes = symmetricTransform(
      encrypt: true,
      transformation: transformation,
      key: key,
      iv: iv,
      input: utf8.encode(data),
    );
    return _bytesToHex(bytes);
  }

  static Uint8List symmetricTransform({
    required bool encrypt,
    required String transformation,
    required Object? key,
    Object? iv,
    required List<int> input,
  }) {
    final parts = transformation.split('/');
    final algorithm = parts.first.trim().toUpperCase();
    final mode = parts.length > 1 ? parts[1].trim().toUpperCase() : 'ECB';
    final padding =
        parts.length > 2 ? parts[2].trim().toUpperCase() : 'PKCS5PADDING';
    var keyBytes = toBytes(key);
    final ivBytes = iv == null ? const <int>[] : toBytes(iv);
    final noPadding = padding == 'NOPADDING';
    if (algorithm == 'DES' ||
        algorithm == 'DESEDE' ||
        algorithm == 'TRIPLEDES' ||
        algorithm == '3DES') {
      keyBytes = _normalizeDesedeKey(keyBytes);
    }
    final engine = _blockEngine(algorithm);
    final inputBytes = Uint8List.fromList(input);
    final keyParam = Uint8List.fromList(keyBytes);
    final ivParam = Uint8List.fromList(ivBytes);
    final cipherMode = mode == 'CBC' ? 'CBC' : mode;
    if (cipherMode != 'CBC' && cipherMode != 'ECB') {
      throw ArgumentError('暂不支持的加密模式: $mode');
    }
    final useCbc = cipherMode == 'CBC' && ivBytes.isNotEmpty;
    if (noPadding) {
      final cipher = useCbc ? CBCBlockCipher(engine) : ECBBlockCipher(engine);
      final params = useCbc
          ? ParametersWithIV<KeyParameter>(KeyParameter(keyParam), ivParam)
          : KeyParameter(keyParam);
      cipher.init(encrypt, params);
      final output = Uint8List(inputBytes.length);
      for (var offset = 0;
          offset < inputBytes.length;
          offset += cipher.blockSize) {
        final end = offset + cipher.blockSize;
        if (end > inputBytes.length) {
          throw ArgumentError('NoPadding 模式下输入长度必须是块大小的整数倍');
        }
        cipher.processBlock(inputBytes, offset, output, offset);
      }
      return output;
    }
    final padded = useCbc
        ? PaddedBlockCipherImpl(PKCS7Padding(), CBCBlockCipher(engine))
        : PaddedBlockCipherImpl(PKCS7Padding(), ECBBlockCipher(engine));
    final params = useCbc
        ? PaddedBlockCipherParameters<CipherParameters, CipherParameters>(
            ParametersWithIV<KeyParameter>(KeyParameter(keyParam), ivParam),
            null,
          )
        : PaddedBlockCipherParameters<CipherParameters, CipherParameters>(
            KeyParameter(keyParam),
            null,
          );
    padded.init(encrypt, params);
    final output = padded.process(inputBytes);
    return output;
  }

  static String timeFormat(int time) {
    return timeFormatUTC(time, 'yyyy-MM-dd HH:mm:ss', null);
  }

  static String timeFormatUTC(int time, String format, int? offsetHours) {
    final date = DateTime.fromMillisecondsSinceEpoch(
      time,
      isUtc: true,
    ).add(Duration(hours: offsetHours ?? 0));
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    final second = date.second.toString().padLeft(2, '0');
    final millisecond = date.millisecond.toString().padLeft(3, '0');
    return format.replaceAllMapped(
      RegExp(r'yyyy|MM|dd|HH|mm|ss|SSS'),
      (match) {
        switch (match.group(0)) {
          case 'yyyy':
            return year;
          case 'MM':
            return month;
          case 'dd':
            return day;
          case 'HH':
            return hour;
          case 'mm':
            return minute;
          case 'ss':
            return second;
          case 'SSS':
            return millisecond;
        }
        return match.group(0) ?? '';
      },
    );
  }

  /// 将 JS 传入的字符串（UTF-8）或字节数组转换为字节列表。
  static List<int> toBytes(Object? value) {
    if (value == null) return const [];
    if (value is List) {
      return value.map((e) => (e as num).toInt() & 0xFF).toList();
    }
    if (value is String) {
      return utf8.encode(value);
    }
    return utf8.encode(value.toString());
  }

  static BlockCipher _blockEngine(String algorithm) {
    switch (algorithm) {
      case 'AES':
        return AESEngine();
      case 'DES':
      case 'DESEDE':
      case 'TRIPLEDES':
      case '3DES':
        return DESedeEngine();
      default:
        throw ArgumentError('暂不支持的对称加密算法: $algorithm');
    }
  }

  static String _bytesToHex(List<int> bytes) {
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  static _DigestAlgorithm _digestAlgorithm(String algorithm) {
    var normalized = algorithm.toUpperCase().replaceAll('-', '');
    if (normalized.startsWith('HMAC')) {
      normalized = normalized.substring(4);
    }
    switch (normalized) {
      case 'MD5':
        return _DigestAlgorithm('MD5', crypto.md5);
      case 'SHA1':
        return _DigestAlgorithm('SHA-1', crypto.sha1);
      case 'SHA256':
        return _DigestAlgorithm('SHA-256', crypto.sha256);
      case 'SHA384':
        return _DigestAlgorithm('SHA-384', crypto.sha384);
      case 'SHA512':
        return _DigestAlgorithm('SHA-512', crypto.sha512);
      default:
        throw ArgumentError('不支持的摘要算法: $algorithm');
    }
  }

  static List<int> _normalizeDesedeKey(List<int> key) {
    if (key.length == 8) return [...key, ...key, ...key];
    if (key.length == 16) return [...key, ...key.sublist(0, 8)];
    return key;
  }
}

class _DigestAlgorithm {
  final String name;

  final crypto.Hash hash;
  const _DigestAlgorithm(this.name, this.hash);
}

class _RsaKeyParts {
  final BigInt modulus;
  final BigInt? publicExponent;
  final BigInt? privateExponent;
  const _RsaKeyParts({
    required this.modulus,
    this.publicExponent,
    this.privateExponent,
  });
}

class _DerElement {
  final int tag;
  final Uint8List value;
  const _DerElement(this.tag, this.value);
}

class _DerReader {
  final Uint8List bytes;
  int position = 0;

  _DerReader(this.bytes);

  _DerElement readElement() {
    if (position >= bytes.length) {
      throw const FormatException('DER 数据不完整');
    }
    final tag = bytes[position++];
    if (position >= bytes.length) {
      throw const FormatException('DER 数据不完整');
    }
    var length = bytes[position++];
    if ((length & 0x80) != 0) {
      final count = length & 0x7F;
      if (count == 0 || count > 4 || position + count > bytes.length) {
        throw const FormatException('DER 长度字段无效');
      }
      length = 0;
      for (var i = 0; i < count; i++) {
        length = (length << 8) | bytes[position++];
      }
    }
    if (position + length > bytes.length) {
      throw const FormatException('DER 数据长度越界');
    }
    final value = Uint8List.fromList(
      bytes.sublist(position, position + length),
    );
    position += length;
    return _DerElement(tag, value);
  }

  List<_DerElement> readAll() {
    final result = <_DerElement>[];
    while (position < bytes.length) {
      result.add(readElement());
    }
    return result;
  }
}
