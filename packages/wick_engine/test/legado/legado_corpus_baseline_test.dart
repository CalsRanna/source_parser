import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wick_engine/legado/model/book_source.dart';
import 'package:wick_engine/legado/source_codec.dart';

/// 264 个真实 Legado 书源的兼容性回归基线。
///
/// 语料位于仓库外（默认 `/tmp/yuedu_corpus_dl/1368.json`，可通过环境变量
/// `LEGADO_CORPUS_PATH` 指定）；文件不存在时自动跳过。扫描只读取 JSON 文本，
/// 不执行语料中的任何脚本。
void main() {
  final corpusPath =
      Platform.environment['LEGADO_CORPUS_PATH'] ??
      '/tmp/yuedu_corpus_dl/1368.json';
  final corpusFile = File(corpusPath);
  final baselineFile = File('test/legado/corpus/yuedu_1368_baseline.json');
  final baseline =
      jsonDecode(baselineFile.readAsStringSync()) as Map<String, dynamic>;
  final skipReason = corpusFile.existsSync()
      ? false
      : '未找到语料文件 $corpusPath（可通过 LEGADO_CORPUS_PATH 指定）';

  const supportedPackagesClasses = {
    'android.graphics.Bitmap',
    'android.graphics.Bitmap.CompressFormat',
    'android.graphics.Bitmap.Config',
    'android.graphics.BitmapFactory',
    'android.graphics.Canvas',
    'android.graphics.Paint',
    'android.graphics.Rect',
    'android.util.Base64',
    'cn.hutool.core.util.HexUtil',
    'cn.hutool.crypto.digest.DigestUtil',
    'com.jayway.jsonpath.JsonPath',
    'io.legado.app.help.http.StrResponse',
    'io.legado.app.model.analyzeRule.AnalyzeRule',
    'java.io.BufferedReader',
    'java.io.ByteArrayInputStream',
    'java.io.ByteArrayOutputStream',
    'java.io.InputStream',
    'java.io.InputStreamReader',
    'java.lang.Byte',
    'java.lang.String',
    'java.lang.StringBuilder',
    'java.lang.System',
    'java.lang.Thread',
    'java.lang.reflect.Array',
    'java.math.BigInteger',
    'java.net.InetSocketAddress',
    'java.net.Socket',
    'java.net.URL',
    'java.net.URLDecoder',
    'java.net.URLEncoder',
    'java.nio.ByteBuffer',
    'java.nio.charset.Charset',
    'java.nio.charset.StandardCharsets',
    'java.security.MessageDigest',
    'java.security.SecureRandom',
    'java.util.ArrayList',
    'java.util.Arrays',
    'java.util.Base64',
    'java.util.HashMap',
    'java.util.UUID',
    'java.util.concurrent.locks.LockSupport',
    'java.util.zip.GZIPInputStream',
    'java.util.zip.GZIPOutputStream',
    'java.util.zip.Inflater',
    'java.util.zip.InflaterInputStream',
    'javax.crypto.Cipher',
    'javax.crypto.Mac',
    'javax.crypto.spec.GCMParameterSpec',
    'javax.crypto.spec.IvParameterSpec',
    'javax.crypto.spec.SecretKeySpec',
    'javax.net.ssl.HostnameVerifier',
    'okhttp3.HttpUrl',
    'okhttp3.MediaType',
    'okhttp3.OkHttpClient',
    'okhttp3.Request',
    'okhttp3.Request.Builder',
    'okhttp3.RequestBody',
    'okhttp3.Response',
    'okio.Buffer',
    'org.jsoup.Connection',
    'org.jsoup.Connection.Method',
    'org.jsoup.Jsoup',
    'org.jsoup.parser.Parser',
  };

  group('264 源真实语料回归基线', () {
    late List<Map<String, dynamic>> rawSources;

    setUpAll(() {
      if (!corpusFile.existsSync()) {
        rawSources = const [];
        return;
      }
      final decoded = jsonDecode(corpusFile.readAsStringSync());
      expect(decoded, isA<List>(), reason: '语料应为 JSON 数组');
      rawSources = (decoded as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    });

    test('语料全部可解析、导入并往返导出', () {
      expect(rawSources.length, baseline['sourceCount']);
      final entities = SourceCodec.decode(corpusFile.readAsStringSync());
      final textSourceCount = rawSources
          .where((item) => (item['bookSourceType'] ?? 0) == 0)
          .length;
      expect(entities.length, textSourceCount);

      var parsed = 0;
      var roundTripped = 0;
      for (var index = 0; index < rawSources.length; index++) {
        final raw = rawSources[index];
        final source = LegadoBookSource.fromJson(raw);
        parsed++;
        final exported = source.toJson();
        final reasonPrefix = '#$index ${source.bookSourceName}';
        for (final key in raw.keys) {
          expect(
            exported.containsKey(key),
            isTrue,
            reason: '$reasonPrefix 往返导出缺失字段 $key',
          );
        }
        for (final ruleKey in const [
          'ruleSearch',
          'ruleExplore',
          'ruleBookInfo',
          'ruleToc',
          'ruleContent',
        ]) {
          if (raw[ruleKey] is Map) {
            expect(
              exported[ruleKey],
              raw[ruleKey],
              reason: '$reasonPrefix 规则字段 $ruleKey 被改写',
            );
          }
        }
        for (final entry in source.extra.entries) {
          expect(
            exported[entry.key],
            entry.value,
            reason: '$reasonPrefix 扩展字段 ${entry.key} 丢失',
          );
        }

        final entity = SourceCodec.fromLegado(source);
        final reExported = SourceCodec.toLegadoJson(entity);
        for (final key in raw.keys) {
          expect(
            reExported.containsKey(key),
            isTrue,
            reason: '$reasonPrefix SourceCodec 往返缺失字段 $key',
          );
        }
        expect(
          reExported['bookSourceName'],
          raw['bookSourceName'],
          reason: reasonPrefix,
        );
        roundTripped++;
      }
      expect(parsed, baseline['parseSuccess']);
      expect(roundTripped, baseline['roundTripSuccess']);
    });

    test('Packages 类与 java 方法扫描不出现基线外缺口', () {
      final classSources = <String, Set<int>>{};
      final javaMethodSources = <String, Set<int>>{};
      final packagesPattern = RegExp(
        r'Packages\.([A-Za-z_$][\w$]*(?:\.[A-Za-z_$][\w$]*)*)',
      );
      final javaMethodPattern = RegExp(r'\bjava\.([A-Za-z_$][\w$]*)\s*\(');

      for (var index = 0; index < rawSources.length; index++) {
        for (final text in _stringsOf(rawSources[index])) {
          for (final match in packagesPattern.allMatches(text)) {
            final className = _packagesClassName(match.group(1)!);
            if (className.isEmpty) continue;
            classSources.putIfAbsent(className, () => {}).add(index);
          }
          for (final match in javaMethodPattern.allMatches(text)) {
            javaMethodSources.putIfAbsent(match.group(1)!, () => {}).add(index);
          }
        }
      }

      expect(classSources.containsKey('okhttp3.OkHttpClient'), isTrue);
      expect(classSources.containsKey('java.nio.ByteBuffer'), isTrue);

      final ignoredProbes = (baseline['knownIgnoredProbeClasses'] as List)
          .map((item) => item.toString())
          .toSet();
      final knownUnsupported = (baseline['knownUnsupportedClasses'] as List)
          .map((item) => item.toString())
          .toSet();
      final unsupported = classSources.keys.toSet()
        ..removeAll(supportedPackagesClasses)
        ..removeAll(ignoredProbes);
      expect(
        unsupported,
        equals(knownUnsupported),
        reason:
            '发现未登记的 Packages 类缺口：'
            '${_formatDifferences(unsupported, knownUnsupported, classSources)}',
      );

      final supportedJavaMethods = _supportedJavaMethods();
      final knownUnsupportedJava =
          (baseline['knownUnsupportedJavaMethods'] as List)
              .map((item) => item.toString())
              .toSet();
      final unsupportedJava = javaMethodSources.keys.toSet()
        ..removeAll(supportedJavaMethods);
      expect(
        unsupportedJava,
        equals(knownUnsupportedJava),
        reason:
            '发现未登记的 java.* 方法缺口：'
            '${_formatDifferences(unsupportedJava, knownUnsupportedJava, javaMethodSources)}',
      );
    });
  }, skip: skipReason);
}

String _formatDifferences(
  Set<String> actual,
  Set<String> expected,
  Map<String, Set<int>> sources,
) {
  final extra = actual.difference(expected).toList()..sort();
  final missing = expected.difference(actual).toList()..sort();
  return '新增=${extra.map((name) => '$name(${sources[name]?.length ?? 0}源)').join(', ')} '
      '基线中已修复=${missing.join(', ')}';
}

String _packagesClassName(String chain) {
  final parts = chain.split('.');
  final result = <String>[];
  var seenClass = false;
  for (final part in parts) {
    if (part.isEmpty) continue;
    final first = part[0];
    final startsUpper =
        first == first.toUpperCase() && first != first.toLowerCase();
    final hasLower = part != part.toUpperCase();
    if (!seenClass) {
      result.add(part);
      if (startsUpper) seenClass = true;
    } else if (startsUpper && hasLower) {
      result.add(part);
    } else {
      break;
    }
  }
  return seenClass ? result.join('.') : '';
}

Iterable<String> _stringsOf(Object? value) sync* {
  if (value is String) {
    yield value;
  } else if (value is Map) {
    for (final entry in value.entries) {
      yield* _stringsOf(entry.value);
    }
  } else if (value is List) {
    for (final item in value) {
      yield* _stringsOf(item);
    }
  }
}

Set<String> _supportedJavaMethods() {
  final host = File('lib/legado/js/legado_js_host.dart').readAsStringSync();
  final start = host.indexOf('Object? _java(String method');
  final end = host.indexOf('Object? _javaAjax', start);
  expect(start, greaterThanOrEqualTo(0));
  expect(end, greaterThan(start));
  final hostCases = RegExp(
    r"case '([^']+)':",
  ).allMatches(host.substring(start, end)).map((match) => match.group(1)!);
  return {
    ...hostCases,
    // quickjs_js_runtime.dart 中挂载到 java 代理的特殊方法。
    'createSymmetricCrypto',
    'ajax',
    'ajaxAll',
    'ajaxTestAll',
    'connect',
    'get',
    'head',
    'post',
    // legado_java_compat_preamble.dart 中通过 Proxy 扩展的方法。
    'createAsymmetricCrypto',
    'getHeaderMap',
    'getCookieStore',
    'getStrResponse',
    'startBrowserAwait',
  };
}
