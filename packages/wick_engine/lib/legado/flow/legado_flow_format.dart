import 'package:wick_engine/legado/net/url_utils.dart';

/// Legado 流程编排中的字段格式化辅助函数。
class LegadoFlowFormat {
  static final _namePattern = RegExp(r'\s+作\s*者.*|\s+\S+\s+著');

  static final _authorPattern = RegExp(r'^\s*作\s*者[:：\s]+|\s+著');
  static final _falsePattern = RegExp(
    r'^(?:false|no|not|0|0\.0)$',
    caseSensitive: false,
  );
  static final _nbspPattern = RegExp(r'(&nbsp;)+');

  static final _espPattern = RegExp(r'(&ensp;|&emsp;)');
  static final _noPrintPattern = RegExp(r'(&thinsp;|&zwnj;|&zwj;| |‌|‍)');
  static final _wrapHtmlPattern = RegExp(
    r'</?(?:div|p|br|hr|h\d|article|dd|dl)[^>]*>',
  );
  static final _commentPattern = RegExp(r'<!--[^>]*-->');
  static final _otherHtmlPattern = RegExp(r'</?[a-zA-Z]+(?=[ >])[^<>]*>');
  static final _indent1Pattern = RegExp(r'\s*\n+\s*');
  static final _indent2Pattern = RegExp(r'^[\n\s]+');
  static final _lastWhitespacePattern = RegExp(r'[\n\s]+$');
  LegadoFlowFormat._();

  /// 解析相对地址为绝对地址。
  static String absoluteUrl(String baseUrl, String url) {
    return LegadoUrlUtils.absoluteUrl(baseUrl, url);
  }

  /// 按书源 `ruleContent.imageStyle` 统一正文图片样式。
  ///
  /// 支持 `FULL`（占满宽度）、`TEXT`（限制在正文宽度内）、`DEFAULT`/`0`
  /// （不修改）以及直接填写 CSS 样式文本。
  static String applyImageStyle(String content, String imageStyle) {
    final style = imageStyle.trim();
    if (style.isEmpty || style == '0') return content;
    final normalized = style.toUpperCase();
    if (normalized == 'DEFAULT') return content;
    final css = switch (normalized) {
      'FULL' => 'width:100%;height:auto;',
      'TEXT' => 'max-width:100%;height:auto;',
      _ => style,
    };
    final imagePattern = RegExp(r'<img\b[^>]*>', caseSensitive: false);
    final stylePattern = RegExp(
      r'''\sstyle\s*=\s*(?:"[^"]*"|'[^']*')''',
      caseSensitive: false,
    );
    return content.replaceAllMapped(imagePattern, (match) {
      var tag = match.group(0)!;
      tag = tag.replaceAll(stylePattern, '');
      if (tag.endsWith('/>')) {
        return '${tag.substring(0, tag.length - 2)} style="$css"/>';
      }
      return '${tag.substring(0, tag.length - 1)} style="$css">';
    });
  }

  /// 对应 Legado `BookHelp.formatBookAuthor`。
  static String formatBookAuthor(String author) {
    return author.replaceAll(_authorPattern, '').trim();
  }

  /// 对应 Legado `BookHelp.formatBookName`。
  static String formatBookName(String name) {
    return name.replaceAll(_namePattern, '').trim();
  }

  /// 对应 Legado `HtmlFormatter.formatIntro`（清理 HTML 并保留段落换行）。
  static String formatIntro(String html) {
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
        .replaceAll(_otherHtmlPattern, '')
        .replaceAll(_indent1Pattern, '\n')
        .replaceAll(_indent2Pattern, '')
        .replaceAll(_lastWhitespacePattern, '');
    return text;
  }

  /// 对应 Legado `String?.isTrue()`。
  static bool isTrue(String? value) {
    if (value == null) return false;
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed == 'null') return false;
    return !_falsePattern.hasMatch(trimmed);
  }

  /// 解析章节链接：对 `,{...}` 选项前的地址部分补全为绝对地址。
  static String resolveChapterUrl({
    required String url,
    required String baseUrl,
    required String title,
    required bool isVolume,
  }) {
    if (isVolume && title.isNotEmpty && url.startsWith(title)) {
      return baseUrl;
    }
    final optionMatch = RegExp(r'\s*,\s*(?=\{)').firstMatch(url);
    final urlBefore = optionMatch == null
        ? url
        : url.substring(0, optionMatch.start);
    final absolute = absoluteUrl(baseUrl, urlBefore);
    if (optionMatch == null) return absolute;
    return '$absolute,${url.substring(optionMatch.end)}';
  }

  /// 对应 Legado `StringUtils.wordCountFormat`。
  static String wordCountFormat(String value) {
    final text = value.trim();
    if (text.isEmpty) return '';
    final count = int.tryParse(text);
    if (count == null) return text;
    if (count <= 0) return '';
    if (count > 10000) {
      final formatted = (count / 10000).toStringAsFixed(1);
      final trimmed = formatted.endsWith('.0')
          ? formatted.substring(0, formatted.length - 2)
          : formatted;
      return '$trimmed万字';
    }
    return '$count字';
  }
}
