import 'dart:convert';

import 'package:source_parser/legado/net/url_utils.dart';

/// 图片书源正文解析出的一张图片。
///
/// [url] 为不带请求选项的图片地址（同时作为 `imageDecode` 脚本的 `src`），
/// [requestUrl] 为保留 `,{...}` 选项的完整地址（供 [AnalyzeUrl] 解析
/// Referer、headers 等选项），[options] 为原始选项后缀（如 `,{"headers":...}`）。
class LegadoImageEntry {
  final String url;
  final String requestUrl;
  final String options;

  const LegadoImageEntry({
    required this.url,
    required this.requestUrl,
    this.options = '',
  });

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is LegadoImageEntry &&
            other.url == url &&
            other.requestUrl == requestUrl;
  }

  @override
  int get hashCode => Object.hash(url, requestUrl);

  @override
  String toString() => 'LegadoImageEntry($url)';
}

/// 从图片书源 `ruleContent.content` 的输出中提取图片地址。
///
/// 支持：
/// - 包含 `<img src="...">`（以及 `amp-img`、`data-src` 等懒加载属性）的 HTML；
/// - 图片地址后附带 `,{...}` JSON 请求选项（选项内可包含双引号）；
/// - 每行一个地址的纯文本 / JSON 数组；
/// - 相对地址按 [baseUrl] 补全；
/// - 解析结果按完整请求地址去重并保持顺序。
class LegadoImageExtractor {
  static final RegExp _imageTagPattern = RegExp(
    r'<(?:amp-)?img\b[^>]*>',
    caseSensitive: false,
  );
  static final RegExp _attrNamePattern = RegExp(r'[a-zA-Z_:][-a-zA-Z0-9_:.]*');
  static final RegExp _paramPattern = RegExp(r'\s*,\s*(?=\{)');
  static final RegExp _tagPattern = RegExp(r'<[^>]*>');
  static final RegExp _urlPattern =
      RegExp(r'''https?://[^\s"'<>]+''', caseSensitive: false);
  static final RegExp _trailingPunctuation = RegExp(r'[),.;]+$');
  static final RegExp _relativeImagePattern = RegExp(
    r'^[^\s<>]+\.(?:jpe?g|png|gif|webp|bmp|avif)(?:[?#].*)?$',
    caseSensitive: false,
  );
  static const List<String> _srcAttributes = [
    'src',
    'data-src',
    'data-original',
    'data-lazy-src',
    'data-r-src',
    'data-url',
    'data-echo',
    'data-srcset',
  ];

  LegadoImageExtractor._();

  /// 提取图片列表；没有可用图片时返回空列表。
  static List<LegadoImageEntry> extract(
    String content, {
    String baseUrl = '',
  }) {
    final text = content.trim();
    if (text.isEmpty) return const [];

    final entries = <LegadoImageEntry>[];
    final seen = <String>{};
    void addCandidate(String raw) {
      final entry = _parseCandidate(raw, baseUrl);
      if (entry == null) return;
      if (seen.add(entry.requestUrl)) entries.add(entry);
    }

    var hasImageTag = false;
    for (final match in _imageTagPattern.allMatches(text)) {
      hasImageTag = true;
      final attrs = _parseAttributes(match.group(0)!);
      for (final name in _srcAttributes) {
        final value = attrs[name]?.trim() ?? '';
        if (value.isEmpty) continue;
        if (name == 'data-srcset') {
          final first = value.split(RegExp(r'\s+')).first;
          if (first.isNotEmpty) addCandidate(first);
        } else {
          addCandidate(value);
        }
        break;
      }
    }
    if (hasImageTag) return entries;

    final unescaped = _unescapeHtml(text);
    final trimmed = unescaped.trim();
    if (trimmed.startsWith('[') || trimmed.startsWith('{')) {
      try {
        final decoded = jsonDecode(trimmed);
        _addJsonCandidates(decoded, addCandidate);
        if (entries.isNotEmpty) return entries;
      } catch (_) {
        // 非合法 JSON 时按普通文本继续解析。
      }
    }

    final stripped = unescaped.replaceAll(_tagPattern, '\n');
    for (final rawLine in stripped.split(RegExp(r'[\r\n]+'))) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      if (_looksLikeUrlLine(line)) {
        addCandidate(line);
        continue;
      }
      for (final match in _urlPattern.allMatches(line)) {
        addCandidate(match.group(0)!.replaceAll(_trailingPunctuation, ''));
      }
    }

    if (entries.isEmpty) {
      for (final match in _urlPattern.allMatches(unescaped)) {
        addCandidate(match.group(0)!.replaceAll(_trailingPunctuation, ''));
      }
    }
    return entries;
  }

  static void _addJsonCandidates(
    Object? value,
    void Function(String raw) add,
  ) {
    void visit(Object? node) {
      if (node is String) {
        final trimmed = node.trim();
        if (trimmed.isNotEmpty) add(trimmed);
        return;
      }
      if (node is List) {
        for (final item in node) {
          visit(item);
        }
        return;
      }
      if (node is Map) {
        for (final key in const [
          'url',
          'src',
          'link',
          'img',
          'image',
          'path',
          'data-src',
          'original',
        ]) {
          final candidate = node[key];
          if (candidate is String && candidate.trim().isNotEmpty) {
            visit(candidate);
            return;
          }
        }
      }
    }

    visit(value);
  }

  static bool _looksLikeUrlLine(String line) {
    final lower = line.toLowerCase();
    if (lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('//') ||
        lower.startsWith('data:image/') ||
        lower.startsWith('/')) {
      return true;
    }
    return _relativeImagePattern.hasMatch(line);
  }

  static LegadoImageEntry? _parseCandidate(String raw, String baseUrl) {
    var text = _unescapeHtml(raw).trim();
    if (text.isEmpty) return null;
    if (text.length >= 2) {
      final first = text[0];
      final last = text[text.length - 1];
      if ((first == '"' && last == '"') || (first == "'" && last == "'")) {
        text = text.substring(1, text.length - 1).trim();
      }
    }
    if (text.isEmpty) return null;

    var urlPart = text;
    var options = '';
    final optionMatch = _paramPattern.firstMatch(text);
    if (optionMatch != null) {
      final candidateUrl = text.substring(0, optionMatch.start).trim();
      final optionJson = text.substring(optionMatch.end).trim();
      if (optionJson.startsWith('{')) {
        try {
          jsonDecode(optionJson);
          urlPart = candidateUrl;
          options = ',$optionJson';
        } catch (_) {
          // 选项 JSON 不合法时丢弃选项，仅保留 URL 部分。
          urlPart = candidateUrl;
        }
      }
    }
    urlPart = urlPart.trim();
    if (urlPart.isEmpty) return null;

    final lower = urlPart.toLowerCase();
    if (lower.startsWith('javascript:') || lower.startsWith('about:')) {
      return null;
    }
    String resolved;
    if (lower.startsWith('data:')) {
      if (!lower.startsWith('data:image/')) return null;
      resolved = urlPart;
    } else {
      resolved = LegadoUrlUtils.absoluteUrl(baseUrl, urlPart);
      if (resolved.isEmpty) return null;
      final resolvedLower = resolved.toLowerCase();
      if (!resolvedLower.startsWith('http://') &&
          !resolvedLower.startsWith('https://') &&
          !resolvedLower.startsWith('data:')) {
        return null;
      }
    }
    return LegadoImageEntry(
      url: resolved,
      requestUrl: '$resolved$options',
      options: options,
    );
  }

  static Map<String, String> _parseAttributes(String tag) {
    final attrs = <String, String>{};
    var index = 0;
    // 跳过 `<` 与标签名。
    while (index < tag.length) {
      final char = tag[index];
      if (_isWhitespace(char) || char == '>' || char == '/') break;
      index++;
    }
    while (index < tag.length) {
      while (index < tag.length && _isWhitespace(tag[index])) {
        index++;
      }
      if (index >= tag.length) break;
      if (tag[index] == '>' || tag[index] == '/') break;
      final nameMatch = _attrNamePattern.matchAsPrefix(tag, index);
      if (nameMatch == null) {
        index++;
        continue;
      }
      final name = nameMatch.group(0)!.toLowerCase();
      index = nameMatch.end;
      while (index < tag.length && _isWhitespace(tag[index])) {
        index++;
      }
      if (index >= tag.length || tag[index] != '=') {
        attrs[name] = '';
        continue;
      }
      index++;
      while (index < tag.length && _isWhitespace(tag[index])) {
        index++;
      }
      final parsed = _readAttributeValue(tag, index);
      if (parsed == null) break;
      attrs[name] = parsed.value;
      index = parsed.nextIndex;
    }
    return attrs;
  }

  /// 读取属性值；对 `url,{...}` 这类在双引号属性中包含 JSON 双引号的值，
  /// 通过花括号配对判断真正的结束引号。
  static ({String value, int nextIndex})? _readAttributeValue(
    String tag,
    int start,
  ) {
    if (start >= tag.length) return null;
    final quote = tag[start];
    if (quote != '"' && quote != "'") {
      var i = start;
      while (i < tag.length && !_isWhitespace(tag[i]) && tag[i] != '>') {
        i++;
      }
      return (value: tag.substring(start, i), nextIndex: i);
    }
    final buffer = StringBuffer();
    var i = start + 1;
    var braceDepth = 0;
    var inJsonString = false;
    var escaped = false;
    while (i < tag.length) {
      final char = tag[i];
      if (braceDepth > 0) {
        buffer.write(char);
        if (escaped) {
          escaped = false;
        } else if (char == r'\') {
          escaped = true;
        } else if (char == '"') {
          inJsonString = !inJsonString;
        } else if (!inJsonString && char == '{') {
          braceDepth++;
        } else if (!inJsonString && char == '}') {
          braceDepth--;
        }
        i++;
        continue;
      }
      if (char == quote) {
        return (value: buffer.toString(), nextIndex: i + 1);
      }
      if (char == '{') {
        braceDepth = 1;
        inJsonString = false;
        escaped = false;
      }
      buffer.write(char);
      i++;
    }
    return (value: buffer.toString(), nextIndex: i);
  }

  static bool _isWhitespace(String char) {
    return char == ' ' ||
        char == '\t' ||
        char == '\n' ||
        char == '\r' ||
        char == '\f';
  }

  static String _unescapeHtml(String input) {
    if (!input.contains('&')) return input;
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
  }
}
