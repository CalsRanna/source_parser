import 'dart:convert';

import 'package:json_path/json_path.dart';

import 'package:source_parser/legado/rule/rule_analyzer.dart';

/// Legado JSONPath 模式的解析器（基于 RFC 9535 的 `json_path` 包）。
class AnalyzeByJsonPath {
  AnalyzeByJsonPath(Object? json) : _json = _parse(json);

  final Object? _json;

  static Object? _parse(Object? json) {
    if (json is String) {
      try {
        return jsonDecode(json);
      } catch (_) {
        return null;
      }
    }
    return json;
  }

  List<Object?> _read(String rule) {
    if (_json == null) return [];
    try {
      return JsonPath(rule).read(_json).map((match) => match.value).toList();
    } catch (_) {
      return [];
    }
  }

  static String _stringify(Object? value) {
    if (value == null) return 'null';
    if (value is String) return value;
    if (value is num || value is bool) return value.toString();
    try {
      return jsonEncode(value);
    } catch (_) {
      return value.toString();
    }
  }

  /// 获取合并后的字符串。
  String? getString(String rule) {
    if (rule.isEmpty) return null;
    final ruleAnalyzes = RuleAnalyzer(rule, code: true);
    final rules = ruleAnalyzes.splitRule(const ['&&', '||']);

    if (rules.length == 1) {
      ruleAnalyzes.reSetPos();
      final replaced = ruleAnalyzes.innerRule(
        r'{$.',
        fr: getString,
      );
      if (replaced.isNotEmpty) return replaced;

      final matches = _read(rule);
      if (matches.isEmpty) return null;
      if (matches.length == 1) {
        final value = matches.first;
        if (value is List) {
          return value.map(_stringify).join('\n');
        }
        return _stringify(value);
      }
      return matches.map(_stringify).join('\n');
    }

    final textList = <String>[];
    for (final rl in rules) {
      final temp = getString(rl);
      if (temp != null && temp.isNotEmpty) {
        textList.add(temp);
        if (ruleAnalyzes.elementsType == '||') break;
      }
    }
    return textList.join('\n');
  }

  /// 获取字符串列表。
  List<String> getStringList(String rule) {
    final result = <String>[];
    if (rule.isEmpty) return result;
    final ruleAnalyzes = RuleAnalyzer(rule, code: true);
    final rules = ruleAnalyzes.splitRule(const ['&&', '||', '%%']);

    if (rules.length == 1) {
      ruleAnalyzes.reSetPos();
      final st = ruleAnalyzes.innerRule(
        r'{$.',
        fr: getString,
      );
      if (st.isNotEmpty) {
        result.add(st);
        return result;
      }

      final matches = _read(rule);
      if (matches.isEmpty) return result;
      if (matches.length == 1) {
        final value = matches.first;
        if (value is List) {
          for (final item in value) {
            result.add(_stringify(item));
          }
        } else {
          result.add(_stringify(value));
        }
      } else {
        for (final match in matches) {
          result.add(_stringify(match));
        }
      }
      return result;
    }

    final results = <List<String>>[];
    for (final rl in rules) {
      final temp = getStringList(rl);
      if (temp.isNotEmpty) {
        results.add(temp);
        if (ruleAnalyzes.elementsType == '||') break;
      }
    }

    if (results.isNotEmpty) {
      if (ruleAnalyzes.elementsType == '%%') {
        for (var i = 0; i < results.first.length; i++) {
          for (final temp in results) {
            if (i < temp.length) result.add(temp[i]);
          }
        }
      } else {
        for (final temp in results) {
          result.addAll(temp);
        }
      }
    }
    return result;
  }

  /// 获取原始对象结果。
  Object? getObject(String rule) {
    final values = _read(rule);
    if (values.isEmpty) return null;
    return values.length == 1 ? values.first : values;
  }

  /// 获取列表结果。
  List<Object?> getList(String rule) {
    final result = <Object?>[];
    if (rule.isEmpty) return result;
    final ruleAnalyzes = RuleAnalyzer(rule, code: true);
    final rules = ruleAnalyzes.splitRule(const ['&&', '||', '%%']);

    if (rules.length == 1) {
      final matches = _read(rules[0]);
      if (matches.length == 1 && matches.first is List) {
        result.addAll(matches.first as List);
      } else {
        result.addAll(matches);
      }
      return result;
    }

    final results = <List<Object?>>[];
    for (final rl in rules) {
      final temp = getList(rl);
      if (temp.isNotEmpty) {
        results.add(temp);
        if (ruleAnalyzes.elementsType == '||') break;
      }
    }

    if (results.isNotEmpty) {
      if (ruleAnalyzes.elementsType == '%%') {
        for (var i = 0; i < results.first.length; i++) {
          for (final temp in results) {
            if (i < temp.length) result.add(temp[i]);
          }
        }
      } else {
        for (final temp in results) {
          result.addAll(temp);
        }
      }
    }
    return result;
  }
}
