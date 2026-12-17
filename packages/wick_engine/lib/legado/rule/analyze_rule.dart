import 'dart:convert';

import 'package:html/dom.dart' as dom;
import 'package:wick_engine/legado/rule/analyze_by_json_path.dart';
import 'package:wick_engine/legado/rule/analyze_by_jsoup.dart';
import 'package:wick_engine/legado/rule/analyze_by_regex.dart';
import 'package:wick_engine/legado/rule/analyze_by_xpath.dart';
import 'package:wick_engine/legado/rule/expression_js_runtime.dart';
import 'package:wick_engine/legado/rule/js_runtime.dart';

/// Legado 规则支持的模式（对应 `AnalyzeRule.Mode`）。
enum AnalyzeMode { xpath, json, defaultMode, js, regex, webJs }

/// Legado `AnalyzeRule` 的 Dart 移植。
///
/// 支持：
/// - 规则模式：默认 JSOUP 语法、`@xpath:` / `/` 开头、`@json:` / `$.` / `$[` 开头、
///   `@js:` / `<js>...</js>`、`:regex` 与 `##` 捕获组引用
/// - `@CSS:` 选择器、`{{}}` 表达式、`@get:{key}`、`@put:{...}`
/// - `##regex##replacement`（及 `##regex##replacement##` 取首个匹配）替换
/// - `&&` / `||` / `%%` 组合规则
/// - `getString` / `getStringList` / `getElements`
class AnalyzeRule implements LegadoJsRuleBridge {
  static const _namedEntities = {
    'amp': '&',
    'lt': '<',
    'gt': '>',
    'quot': '"',
    'apos': "'",
    'nbsp': ' ',
    'ensp': ' ',
    'emsp': ' ',
    'thinsp': ' ',
    'copy': '©',
    'reg': '®',
    'hellip': '…',
    'mdash': '—',
    'ndash': '–',
    'lsquo': '‘',
    'rsquo': '’',
    'ldquo': '“',
    'rdquo': '”',
    'middot': '·',
    'bull': '•',
    'times': '×',
    'divide': '÷',
  };

  Object? _content;
  String _baseUrl;
  bool _isJson = false;
  bool _isRegex = false;

  final LegadoVariableStore variables;
  final LegadoJsRuntime _jsRuntime;
  final Map<String, Object?> _jsBindings;
  final Map<String, String> _context;
  final String _jsLib;
  final Map<String, String> _localBindings = {};

  AnalyzeRule({
    Object? content,
    String baseUrl = '',
    LegadoVariableStore? variables,
    LegadoJsRuntime? jsRuntime,
    Map<String, Object?> jsBindings = const {},
    Map<String, String> context = const {},
    String jsLib = '',
  }) : _content = content ?? '',
       _baseUrl = baseUrl,
       variables = variables ?? LegadoVariableStore(),
       _jsRuntime = jsRuntime ?? const LegadoExpressionJsRuntime(),
       _jsBindings = Map<String, Object?>.from(jsBindings),
       _context = Map<String, String>.from(context),
       _jsLib = jsLib {
    _isJson = _detectJson(_content);
  }

  @override
  String get baseUrl => _baseUrl;

  @override
  Object? get content => _content;

  // ---------------------------------------------------------------------------
  // JS 执行
  // ---------------------------------------------------------------------------

  Object? evalJS(String jsStr, [Object? result]) {
    final runtime = _jsRuntime;
    if (_jsLib.trim().isNotEmpty && runtime is LegadoJsLibraryBindable) {
      (runtime as LegadoJsLibraryBindable).ensureJsLibrary(_jsLib, {
        if (_jsBindings['source'] != null) 'source': _jsBindings['source'],
      });
    }
    final bindings = <String, Object?>{
      'baseUrl': _baseUrl,
      'src': _content,
      ..._context,
      ..._jsBindings,
      ..._localBindings,
    };
    final page = _localBindings['page'] ?? _context['page'];
    if (page != null) {
      bindings['page'] = int.tryParse(page) ?? page;
    }
    bindings['result'] = result;
    final LegadoJsRuleBindable? bindable = runtime is LegadoJsRuleBindable
        ? runtime as LegadoJsRuleBindable
        : null;
    bindable?.pushRule(this);
    try {
      return runtime.evaluate(jsStr, bindings);
    } finally {
      bindable?.popRule();
    }
  }

  @override
  String get(String key) {
    final local = _localBindings[key];
    if (local != null) return local;
    final context = _context[key];
    if (context != null) return context;
    return variables.get(key);
  }

  /// 获取单个元素/对象（对应 Legado `AnalyzeRule.getElement`）。
  Object? getElement(String? ruleStr, {Object? content}) {
    if (ruleStr == null || ruleStr.isEmpty) return null;
    final ruleList = _splitSourceRule(ruleStr, allInOne: true);
    Object? result = content ?? _content;
    for (final sourceRule in ruleList) {
      _putRule(sourceRule.putMap);
      if (result == null) continue;
      final rule = sourceRule.rule;
      switch (sourceRule.mode) {
        case AnalyzeMode.regex:
          result = AnalyzeByRegex.getElement(
            result.toString(),
            _splitNotBlank(rule, '&&'),
          );
        case AnalyzeMode.webJs:
          result = _parseWebJsObject(_webJsResult(rule, result));
        case AnalyzeMode.js:
          result = evalJS(rule, result);
        case AnalyzeMode.json:
          result = AnalyzeByJsonPath(result).getObject(rule);
        case AnalyzeMode.xpath:
          result = AnalyzeByXPath(result).getString(rule);
        case AnalyzeMode.defaultMode:
          result = AnalyzeByJsoup(result).getElements(rule);
      }
      if (result is List && result.isNotEmpty) {
        result = result.first;
      }
      if (sourceRule.replaceRegex.isNotEmpty) {
        result = _replaceRegex(result.toString(), sourceRule);
      }
    }
    return result;
  }

  /// 获取元素/对象列表。
  @override
  List<Object> getElements(String? ruleStr, {Object? content}) {
    if (ruleStr == null || ruleStr.isEmpty) return [];
    final ruleList = _splitSourceRule(ruleStr, allInOne: true);
    Object? result = content ?? _content;

    for (final sourceRule in ruleList) {
      _putRule(sourceRule.putMap);
      if (result == null) continue;
      final rule = sourceRule.rule;
      switch (sourceRule.mode) {
        case AnalyzeMode.regex:
          result = AnalyzeByRegex.getElement(
            result.toString(),
            _splitNotBlank(rule, '&&'),
          );
        case AnalyzeMode.webJs:
          result = _parseWebJsArray(_webJsResult(rule, result));
        case AnalyzeMode.js:
          result = evalJS(rule, result);
        case AnalyzeMode.json:
          result = AnalyzeByJsonPath(result).getList(rule);
        case AnalyzeMode.xpath:
          result = AnalyzeByXPath(result).getElements(rule);
        case AnalyzeMode.defaultMode:
          result = AnalyzeByJsoup(result).getElements(rule);
      }
    }
    if (result is List) {
      return result.where((item) => item != null).cast<Object>().toList();
    }
    if (result == null) return [];
    return [result];
  }

  /// 获取文本结果。
  @override
  String getString(
    String? ruleStr, {
    Object? content,
    bool isUrl = false,
    bool unescape = true,
  }) {
    if (ruleStr == null || ruleStr.isEmpty) return '';
    final ruleList = _splitSourceRule(ruleStr);
    return _getStringByRules(
      ruleList,
      mContent: content,
      isUrl: isUrl,
      unescape: unescape,
    );
  }

  /// 获取文本列表。
  @override
  List<String>? getStringList(
    String? ruleStr, {
    Object? content,
    bool isUrl = false,
  }) {
    if (ruleStr == null || ruleStr.isEmpty) return null;
    final ruleList = _splitSourceRule(ruleStr);
    return _getStringListByRules(ruleList, mContent: content, isUrl: isUrl);
  }

  // ---------------------------------------------------------------------------
  // 变量存取
  // ---------------------------------------------------------------------------

  @override
  String put(String key, String value) {
    return variables.put(key, value);
  }

  // ---------------------------------------------------------------------------
  // getString / getStringList
  // ---------------------------------------------------------------------------

  /// 增加一个暴露给 JS 的变量（如 `book`、`chapter`、`source`）。
  void putJsBinding(String key, Object? value) {
    _jsBindings[key] = value;
  }

  AnalyzeRule setBaseUrl(String baseUrl) {
    _baseUrl = baseUrl;
    return this;
  }

  @override
  AnalyzeRule setContent(Object? content, {String? baseUrl}) {
    _content = content ?? '';
    _isJson = _detectJson(_content);
    if (baseUrl != null) _baseUrl = baseUrl;
    return this;
  }

  AnalyzeRule setLocal(String key, String value) {
    _localBindings[key] = value;
    return this;
  }

  // ---------------------------------------------------------------------------
  // URL 与 HTML 实体
  // ---------------------------------------------------------------------------

  String _absoluteUrl(String url) {
    final value = url.trim();
    if (value.isEmpty) return '';
    if (value.startsWith('data:')) return value;
    final lower = value.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return value;
    }
    if (_baseUrl.isEmpty) return value;
    try {
      final base = Uri.parse(_baseUrl);
      return base.resolve(value).toString();
    } catch (_) {
      return value;
    }
  }

  String _getStringByRules(
    List<_SourceRule> ruleList, {
    Object? mContent,
    bool isUrl = false,
    bool unescape = true,
  }) {
    var result = _getStringResult(ruleList, mContent: mContent, isUrl: isUrl);
    var str = result ?? '';
    if (unescape && str.contains('&')) {
      str = _unescapeHtml4(str);
    }
    if (isUrl) {
      if (str.trim().isEmpty) return _baseUrl;
      return _absoluteUrl(str);
    }
    return str;
  }

  // ---------------------------------------------------------------------------
  // @webJs 规则支持
  // ---------------------------------------------------------------------------

  List<String>? _getStringListByRules(
    List<_SourceRule> ruleList, {
    Object? mContent,
    bool isUrl = false,
  }) {
    Object? result;
    final content = mContent ?? _content;

    if (content is Map && ruleList.isNotEmpty) {
      final sourceRule = ruleList.first;
      _putRule(sourceRule.putMap);
      sourceRule.makeUpRule(content, this);
      Object? value;
      if (sourceRule.mode == AnalyzeMode.js) {
        value = evalJS(sourceRule.rule, content);
      } else if (sourceRule.mode == AnalyzeMode.regex) {
        value = sourceRule.rule;
      } else if (sourceRule.rule.startsWith(r'$') ||
          sourceRule.rule.toLowerCase().startsWith('@json:')) {
        value = AnalyzeByJsonPath(content).getStringList(sourceRule.rule);
      } else {
        value = content[sourceRule.rule] ?? content[sourceRule.rule.trim()];
      }
      if (sourceRule.replaceRegex.isNotEmpty) {
        if (value is List) {
          value = value
              .map((e) => _replaceRegex(e.toString(), sourceRule))
              .toList();
        } else if (value != null) {
          value = _replaceRegex(value.toString(), sourceRule);
        }
      }
      return _normalizeStringList(value, isUrl: isUrl);
    }

    result = content;
    for (final sourceRule in ruleList) {
      _putRule(sourceRule.putMap);
      sourceRule.makeUpRule(result, this);
      if (result == null) continue;
      final rule = sourceRule.rule;
      if (rule.trim().isNotEmpty) {
        switch (sourceRule.mode) {
          case AnalyzeMode.webJs:
            result = _webJsResult(rule, result);
          case AnalyzeMode.js:
            result = evalJS(rule, result);
          case AnalyzeMode.json:
            result = AnalyzeByJsonPath(result).getStringList(rule);
          case AnalyzeMode.xpath:
            result = AnalyzeByXPath(result).getStringList(rule);
          case AnalyzeMode.defaultMode:
            result = AnalyzeByJsoup(result).getStringList(rule);
          case AnalyzeMode.regex:
            result = rule;
        }
      }
      if (sourceRule.replaceRegex.isNotEmpty && result != null) {
        if (result is List) {
          result = result
              .map((item) => _replaceRegex(item.toString(), sourceRule))
              .toList();
        } else {
          result = _replaceRegex(result.toString(), sourceRule);
        }
      }
    }

    return _normalizeStringList(result, isUrl: isUrl);
  }

  String? _getStringResult(
    List<_SourceRule> ruleList, {
    Object? mContent,
    bool isUrl = false,
  }) {
    Object? result;
    final content = mContent ?? _content;

    if (content is Map && ruleList.isNotEmpty) {
      final sourceRule = ruleList.first;
      _putRule(sourceRule.putMap);
      sourceRule.makeUpRule(content, this);
      Object? value;
      if (sourceRule.mode == AnalyzeMode.js) {
        value = evalJS(sourceRule.rule, content);
      } else if (sourceRule.mode == AnalyzeMode.regex) {
        value = sourceRule.rule;
      } else if (sourceRule.rule.startsWith(r'$') ||
          sourceRule.rule.toLowerCase().startsWith('@json:')) {
        value = AnalyzeByJsonPath(content).getString(sourceRule.rule);
      } else {
        value = content[sourceRule.rule] ?? content[sourceRule.rule.trim()];
      }
      var text = value?.toString() ?? '';
      if (sourceRule.replaceRegex.isNotEmpty) {
        text = _replaceRegex(text, sourceRule);
      }
      return text;
    }

    result = content;
    for (final sourceRule in ruleList) {
      _putRule(sourceRule.putMap);
      sourceRule.makeUpRule(result, this);
      if (result == null) continue;
      final rule = sourceRule.rule;
      if (rule.trim().isNotEmpty || sourceRule.replaceRegex.isEmpty) {
        switch (sourceRule.mode) {
          case AnalyzeMode.webJs:
            result = _webJsResult(rule, result);
          case AnalyzeMode.js:
            result = evalJS(rule, result);
          case AnalyzeMode.json:
            result = AnalyzeByJsonPath(result).getString(rule);
          case AnalyzeMode.xpath:
            result = AnalyzeByXPath(result).getString(rule);
          case AnalyzeMode.defaultMode:
            if (isUrl) {
              result = AnalyzeByJsoup(result).getString0(rule);
            } else {
              result = AnalyzeByJsoup(result).getString(rule);
            }
          case AnalyzeMode.regex:
            result = rule;
        }
      }
      if (result != null && sourceRule.replaceRegex.isNotEmpty) {
        result = _replaceRegex(result.toString(), sourceRule);
      }
    }
    if (result == null) return null;
    return result.toString();
  }

  List<String>? _normalizeStringList(Object? result, {bool isUrl = false}) {
    if (result == null) return null;
    List<String> list;
    if (result is String) {
      list = result.split('\n');
    } else if (result is List) {
      list = result.map((item) => item?.toString() ?? '').toList();
    } else {
      list = [result.toString()];
    }
    if (isUrl) {
      final urlList = <String>[];
      for (final url in list) {
        final absolute = _absoluteUrl(url);
        if (absolute.isNotEmpty && !urlList.contains(absolute)) {
          urlList.add(absolute);
        }
      }
      return urlList;
    }
    return list;
  }

  // ---------------------------------------------------------------------------
  // put / 规则拆分
  // ---------------------------------------------------------------------------

  void _putRule(Map<String, String> map) {
    for (final entry in map.entries) {
      put(entry.key, getString(entry.value));
    }
  }

  // ---------------------------------------------------------------------------
  // 正则替换
  // ---------------------------------------------------------------------------

  String _replaceRegex(String result, _SourceRule rule) {
    if (rule.replaceRegex.isEmpty) return result;
    final regex = _compileRegex(rule.replaceRegex);
    if (rule.replaceFirst) {
      if (regex == null) return rule.replacement;
      try {
        final match = regex.firstMatch(result);
        if (match == null) return '';
        final matched = match.group(0) ?? '';
        return _replaceFirstWith(regex, matched, rule.replacement);
      } catch (_) {
        return rule.replacement;
      }
    } else {
      if (regex != null) {
        try {
          return _replaceAllWith(regex, result, rule.replacement);
        } catch (_) {
          return result;
        }
      }
      return result.replaceAll(rule.replaceRegex, rule.replacement);
    }
  }

  // ---------------------------------------------------------------------------
  // getElements
  // ---------------------------------------------------------------------------

  /// 拆分包含 JS 片段（`@js:`、`<js></js>`、`@webjs:`）的规则字符串。
  List<_SourceRule> _splitSourceRule(String? ruleStr, {bool allInOne = false}) {
    if (ruleStr == null || ruleStr.isEmpty) return [];
    final ruleList = <_SourceRule>[];
    var mMode = AnalyzeMode.defaultMode;
    var start = 0;
    if (allInOne && ruleStr.startsWith(':')) {
      mMode = AnalyzeMode.regex;
      _isRegex = true;
      start = 1;
    } else if (_isRegex) {
      mMode = AnalyzeMode.regex;
    }

    final jsPattern = RegExp(
      r'<js>([\w\W]*?)</js>|@js:([\w\W]*)',
      caseSensitive: false,
    );
    for (final matcher in jsPattern.allMatches(ruleStr)) {
      if (matcher.start > start) {
        final tmp = ruleStr.substring(start, matcher.start).trim();
        if (tmp.isNotEmpty) {
          ruleList.add(_SourceRule(tmp, mMode, _isJson));
        }
      }
      ruleList.add(
        _SourceRule(
          matcher.group(2) ?? matcher.group(1) ?? '',
          AnalyzeMode.js,
          _isJson,
        ),
      );
      start = matcher.end;
    }

    final webJsPattern = RegExp(r'@webjs:([\w\W]{5,})', caseSensitive: false);
    for (final matcher in webJsPattern.allMatches(ruleStr)) {
      if (matcher.start > start) {
        final tmp = ruleStr.substring(start, matcher.start).trim();
        if (tmp.isNotEmpty) {
          ruleList.add(_SourceRule(tmp, mMode, _isJson));
        }
      }
      ruleList.add(
        _SourceRule(matcher.group(1) ?? '', AnalyzeMode.webJs, _isJson),
      );
      start = matcher.end;
    }

    if (ruleStr.length > start) {
      final tmp = ruleStr.substring(start).trim();
      if (tmp.isNotEmpty) {
        ruleList.add(_SourceRule(tmp, mMode, _isJson));
      }
    }
    return ruleList;
  }

  /// 执行 `@webJs` 规则：通过重放机制让外层 [LegadoWebViewRunner] 在 WebView 中
  /// 载入 HTML 并运行页面脚本。
  String _webJsResult(String jsStr, Object? result) {
    final runtime = _jsRuntime;
    if (runtime is! LegadoJsReplayMemo) {
      throw const LegadoJsUnsupportedException('当前 JS 运行时暂不支持 @webJs 规则');
    }
    final replay = runtime as LegadoJsReplayMemo;
    final params = <String, Object?>{
      'url': _baseUrl,
      'html': _contentToHtml(_content),
      'javaScript': jsStr,
      'result': _encodeWebJsResult(result),
      'isRule': true,
    };
    final request = LegadoJsPendingRequest(
      id: LegadoJsPendingRequest.buildId('webView', params),
      kind: 'webView',
      params: params,
    );
    final memo = replay.readReplayMemo(request.id);
    if (memo == null) {
      replay.suspendForReplay(request);
    }
    return memo['body']?.toString() ?? '';
  }

  /// 将 HTML 实体转义还原为文本（对应 `StringEscapeUtils.unescapeHtml4`）。
  static String unescapeHtml4(String input) => _unescapeHtml4(input);

  static RegExp? _compileRegex(String regex) {
    try {
      return RegExp(regex);
    } catch (_) {
      return null;
    }
  }

  static String _contentToHtml(Object? content) {
    if (content == null) return '';
    if (content is String) return content;
    if (content is dom.Element) return content.outerHtml;
    if (content is dom.Document)
      return content.documentElement?.outerHtml ?? '';
    return content.toString();
  }

  static bool _detectJson(Object? content) {
    if (content is! String) return false;
    final str = content.trim();
    return (str.startsWith('{') && str.endsWith('}')) ||
        (str.startsWith('[') && str.endsWith(']'));
  }

  static String _encodeWebJsResult(Object? result) {
    if (result == null) return 'null';
    if (result is String) return jsonEncode(result);
    if (result is dom.Element) return jsonEncode(result.outerHtml);
    if (result is dom.Document) {
      return jsonEncode(result.documentElement?.outerHtml ?? '');
    }
    if (result is num || result is bool || result is List || result is Map) {
      return jsonEncode(result);
    }
    return jsonEncode(result.toString());
  }

  static String _expandReplacement(Match match, String replacement) {
    final out = StringBuffer();
    var i = 0;
    while (i < replacement.length) {
      final c = replacement[i];
      if (c == '\\' && i + 1 < replacement.length) {
        out.write(replacement[i + 1]);
        i += 2;
        continue;
      }
      if (c == r'$' && i + 1 < replacement.length) {
        final next = replacement[i + 1];
        if (next == r'$') {
          out.write(r'$');
          i += 2;
          continue;
        }
        if (_isDigit(next)) {
          var j = i + 1;
          var digits = '';
          while (j < replacement.length &&
              _isDigit(replacement[j]) &&
              digits.length < 2) {
            digits += replacement[j];
            j++;
          }
          var groupNum = int.parse(digits);
          if (groupNum > match.groupCount && digits.length == 2) {
            groupNum = int.parse(digits[0]);
            j = i + 2;
          }
          if (groupNum <= match.groupCount) {
            out.write(match.group(groupNum) ?? '');
            i = j;
            continue;
          }
        }
      }
      out.write(c);
      i++;
    }
    return out.toString();
  }

  static bool _isDigit(String c) {
    final unit = c.codeUnitAt(0);
    return unit >= 0x30 && unit <= 0x39;
  }

  static List<Object> _parseWebJsArray(String body) {
    final text = body.trim();
    if (text.isEmpty) return [];
    try {
      final decoded = jsonDecode(text);
      if (decoded is List) return decoded.cast<Object>().toList();
      if (decoded is Map) return [Map<String, dynamic>.from(decoded)];
    } catch (_) {
      // 非 JSON 时按单行文本处理。
    }
    return [text];
  }

  static Object? _parseWebJsObject(String body) {
    final text = body.trim();
    if (text.isEmpty) return null;
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      return decoded;
    } catch (_) {
      return text;
    }
  }

  static String _replaceAllWith(
    RegExp regex,
    String input,
    String replacement,
  ) {
    return input.replaceAllMapped(
      regex,
      (match) => _expandReplacement(match, replacement),
    );
  }

  static String _replaceFirstWith(
    RegExp regex,
    String input,
    String replacement,
  ) {
    var done = false;
    return input.replaceAllMapped(regex, (match) {
      if (done) return match.group(0) ?? '';
      done = true;
      return _expandReplacement(match, replacement);
    });
  }

  static List<String> _splitNotBlank(String rule, String delimiter) {
    return rule
        .split(delimiter)
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  static String _unescapeHtml4(String input) {
    final buffer = StringBuffer();
    var i = 0;
    while (i < input.length) {
      final c = input[i];
      if (c != '&') {
        buffer.write(c);
        i++;
        continue;
      }
      final semi = input.indexOf(';', i + 1);
      if (semi == -1 || semi - i > 10) {
        buffer.write(c);
        i++;
        continue;
      }
      final entity = input.substring(i + 1, semi);
      String? replacement;
      if (entity.startsWith('#x') || entity.startsWith('#X')) {
        final code = int.tryParse(entity.substring(2), radix: 16);
        if (code != null) replacement = String.fromCharCode(code);
      } else if (entity.startsWith('#')) {
        final code = int.tryParse(entity.substring(1));
        if (code != null) replacement = String.fromCharCode(code);
      } else {
        replacement = _namedEntities[entity];
      }
      if (replacement != null) {
        buffer.write(replacement);
        i = semi + 1;
      } else {
        buffer.write(c);
        i++;
      }
    }
    return buffer.toString();
  }
}

/// 规则执行过程中 `@put` / `@get` 等变量与书源/书籍级别变量共用的存储。
class LegadoVariableStore {
  final Map<String, String> _values = {};

  Map<String, String> get values => Map.unmodifiable(_values);

  void clear() => _values.clear();

  bool containsKey(String key) => _values.containsKey(key);

  String get(String key) => _values[key] ?? '';

  String put(String key, String value) {
    _values[key] = value;
    return value;
  }
}

class _SourceRule {
  static const _getRuleType = -2;

  static const _jsRuleType = -1;
  static const _defaultRuleType = 0;
  late AnalyzeMode mode;

  String rule = '';
  String replaceRegex = '';
  String replacement = '';
  bool replaceFirst = false;
  final Map<String, String> putMap = {};
  final List<String> ruleParam = [];
  final List<int> ruleType = [];
  _SourceRule(
    String ruleStr, [
    AnalyzeMode mode = AnalyzeMode.defaultMode,
    bool isJson = false,
  ]) {
    var currentMode = mode;
    var rule = '';
    if (currentMode == AnalyzeMode.js || currentMode == AnalyzeMode.regex) {
      rule = ruleStr;
    } else {
      final lower = ruleStr.toLowerCase();
      if (lower.startsWith('@css:')) {
        currentMode = AnalyzeMode.defaultMode;
        rule = ruleStr;
      } else if (ruleStr.startsWith('@@')) {
        currentMode = AnalyzeMode.defaultMode;
        rule = ruleStr.substring(2);
      } else if (lower.startsWith('@xpath:')) {
        currentMode = AnalyzeMode.xpath;
        rule = ruleStr.substring(7);
      } else if (lower.startsWith('@json:')) {
        currentMode = AnalyzeMode.json;
        rule = ruleStr.substring(6);
      } else if (isJson ||
          ruleStr.startsWith(r'$.') ||
          ruleStr.startsWith(r'$[')) {
        currentMode = AnalyzeMode.json;
        rule = ruleStr;
      } else if (ruleStr.startsWith('/')) {
        currentMode = AnalyzeMode.xpath;
        rule = ruleStr;
      } else {
        rule = ruleStr;
      }
    }
    this.mode = currentMode;

    rule = _splitPutRule(rule, putMap);

    var start = 0;
    final evalPattern = RegExp(
      r'@get:\{[^}]+?\}|\{\{[\w\W]*?\}\}',
      caseSensitive: false,
    );
    final evalMatches = evalPattern.allMatches(rule).toList();
    if (evalMatches.isNotEmpty) {
      final first = evalMatches.first;
      if (this.mode != AnalyzeMode.js && this.mode != AnalyzeMode.regex) {
        final prefix = rule.substring(0, first.start);
        if (first.start == 0 || !prefix.contains('##')) {
          this.mode = AnalyzeMode.regex;
        }
      }
      for (final matcher in evalMatches) {
        if (matcher.start > start) {
          _splitRegex(rule.substring(start, matcher.start));
        }
        final tmp = matcher.group(0)!;
        if (tmp.toLowerCase().startsWith('@get:')) {
          ruleType.add(_getRuleType);
          ruleParam.add(tmp.substring(6, tmp.length - 1));
        } else if (tmp.startsWith('{{')) {
          ruleType.add(_jsRuleType);
          ruleParam.add(tmp.substring(2, tmp.length - 2));
        } else {
          _splitRegex(tmp);
        }
        start = matcher.end;
      }
    }
    if (rule.length > start) {
      _splitRegex(rule.substring(start));
    }
    this.rule = rule;
  }

  int getParamSize() => ruleParam.length;

  /// 替换 `@get`、`{{}}`、`$1` 等占位内容，并分离 `##` 正则替换。
  void makeUpRule(Object? result, AnalyzeRule analyzeRule) {
    if (ruleParam.isNotEmpty) {
      final pieces = <String>[];
      for (var index = 0; index < ruleParam.length; index++) {
        final regType = ruleType[index];
        if (regType > _defaultRuleType) {
          if (result is List && result.length > regType) {
            pieces.add(result[regType]?.toString() ?? '');
          } else {
            pieces.add(ruleParam[index]);
          }
        } else if (regType == _jsRuleType) {
          final param = ruleParam[index];
          if (_isRule(param)) {
            final ruleList = [
              _SourceRule(param, AnalyzeMode.defaultMode, analyzeRule._isJson),
            ];
            pieces.add(analyzeRule._getStringByRules(ruleList));
          } else {
            final jsEval = analyzeRule.evalJS(param, result);
            pieces.add(_jsResultToString(jsEval));
          }
        } else if (regType == _getRuleType) {
          pieces.add(analyzeRule.get(ruleParam[index]));
        } else {
          pieces.add(ruleParam[index]);
        }
      }
      rule = pieces.join();
    }

    final ruleStrS = rule.split('##');
    rule = ruleStrS[0].trim();
    if (ruleStrS.length > 1) {
      replaceRegex = ruleStrS[1];
    }
    if (ruleStrS.length > 2) {
      replacement = ruleStrS[2];
    }
    if (ruleStrS.length > 3) {
      replaceFirst = true;
    }
  }

  String _splitPutRule(String ruleStr, Map<String, String> putMap) {
    final putPattern = RegExp(r'@put:(\{[^}]+?\})', caseSensitive: false);
    var value = ruleStr;
    final matches = putPattern.allMatches(ruleStr).toList();
    for (final matcher in matches) {
      value = value.replaceAll(matcher.group(0)!, '');
      final putJsonStr = matcher.group(1)!;
      try {
        final decoded = jsonDecode(putJsonStr);
        if (decoded is Map) {
          decoded.forEach((key, item) {
            putMap[key.toString()] = item?.toString() ?? '';
          });
        }
      } catch (_) {
        // 忽略非规范 JSON 的 @put 配置。
      }
    }
    return value;
  }

  void _splitRegex(String ruleStr) {
    var start = 0;
    final head = ruleStr.split('##')[0];
    final regexPattern = RegExp(r'\$\d{1,2}');
    final matches = regexPattern.allMatches(head).toList();
    if (matches.isNotEmpty) {
      if (mode != AnalyzeMode.js && mode != AnalyzeMode.regex) {
        mode = AnalyzeMode.regex;
      }
      for (final matcher in matches) {
        if (matcher.start > start) {
          ruleType.add(_defaultRuleType);
          ruleParam.add(ruleStr.substring(start, matcher.start));
        }
        final tmp = matcher.group(0)!;
        ruleType.add(int.parse(tmp.substring(1)));
        ruleParam.add(tmp);
        start = matcher.end;
      }
    }
    if (ruleStr.length > start) {
      ruleType.add(_defaultRuleType);
      ruleParam.add(ruleStr.substring(start));
    }
  }

  static bool _isRule(String ruleStr) {
    return ruleStr.startsWith('@') ||
        ruleStr.startsWith(r'$.') ||
        ruleStr.startsWith(r'$[') ||
        ruleStr.startsWith('//');
  }

  static String _jsResultToString(Object? value) {
    if (value == null) return '';
    if (value is String) return value;
    if (value is double &&
        value.isFinite &&
        value == value.truncateToDouble()) {
      return value.toInt().toString();
    }
    return value.toString();
  }
}
