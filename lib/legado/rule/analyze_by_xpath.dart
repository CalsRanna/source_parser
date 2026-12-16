import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:xpath_selector/xpath_selector.dart';
import 'package:xpath_selector_html_parser/xpath_selector_html_parser.dart';

import 'package:source_parser/legado/rule/rule_analyzer.dart';

/// Legado XPath 模式的解析器（基于 `xpath_selector`）。
class AnalyzeByXPath {
  AnalyzeByXPath(Object doc) : _root = _parse(doc);

  final XPathNode<dom.Node> _root;

  static XPathNode<dom.Node> _parse(Object doc) {
    if (doc is XPathNode<dom.Node>) return doc;
    if (doc is dom.Node) return HtmlNodeTree(doc);
    final html = _normalizeSourceHtml(doc.toString());
    final document = html_parser.parse(html);
    return HtmlNodeTree(document);
  }

  static String _normalizeSourceHtml(String html) {
    var result = html;
    if (result.endsWith('</td>')) {
      result = '<tr>$result</tr>';
    }
    if (result.endsWith('</tr>') || result.endsWith('</tbody>')) {
      result = '<table>$result</table>';
    }
    return result;
  }

  XPathResult<dom.Node>? _query(String xpath) {
    try {
      return _root.queryXPath(xpath);
    } catch (_) {
      if (xpath.startsWith('.//')) {
        try {
          return _root.queryXPath(xpath.substring(1));
        } catch (_) {
          return null;
        }
      }
      return null;
    }
  }

  static List<String> _resultStrings(XPathResult<dom.Node> result) {
    if (result.attrs.isNotEmpty) {
      return result.attrs.whereType<String>().toList();
    }
    return result.nodes.map(_nodeToString).toList();
  }

  static String _nodeToString(XPathNode<dom.Node> node) {
    final value = node.node;
    if (value is dom.Element) return value.outerHtml;
    if (value is dom.Text) return value.data;
    if (value is dom.Comment) return value.data ?? '';
    return value.toString();
  }

  /// 获取元素节点列表。
  List<XPathNode<dom.Node>> getElements(String xPath) {
    if (xPath.isEmpty) return [];
    try {
      final ruleAnalyzes = RuleAnalyzer(xPath);
      final rules = ruleAnalyzes.splitRule(const ['&&', '||', '%%']);

      if (rules.length == 1) {
        return _query(rules[0])?.nodes ?? [];
      }

      final results = <List<XPathNode<dom.Node>>>[];
      for (final rl in rules) {
        final temp = getElements(rl);
        if (temp.isNotEmpty) {
          results.add(temp);
          if (ruleAnalyzes.elementsType == '||') break;
        }
      }

      final nodes = <XPathNode<dom.Node>>[];
      if (results.isNotEmpty) {
        if (ruleAnalyzes.elementsType == '%%') {
          for (var i = 0; i < results.first.length; i++) {
            for (final temp in results) {
              if (i < temp.length) nodes.add(temp[i]);
            }
          }
        } else {
          for (final temp in results) {
            nodes.addAll(temp);
          }
        }
      }
      return nodes;
    } catch (_) {
      return [];
    }
  }

  /// 获取字符串列表。
  List<String> getStringList(String xPath) {
    final result = <String>[];
    if (xPath.isEmpty) return result;
    try {
      final ruleAnalyzes = RuleAnalyzer(xPath);
      final rules = ruleAnalyzes.splitRule(const ['&&', '||', '%%']);

      if (rules.length == 1) {
        final queryResult = _query(rules[0]);
        if (queryResult != null) {
          result.addAll(_resultStrings(queryResult));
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
    } catch (_) {
      return result;
    }
  }

  /// 获取合并后的字符串，多个结果以换行连接；无结果返回 null。
  String? getString(String rule) {
    if (rule.isEmpty) return null;
    try {
      final ruleAnalyzes = RuleAnalyzer(rule);
      final rules = ruleAnalyzes.splitRule(const ['&&', '||']);
      if (rules.length == 1) {
        final queryResult = _query(rules[0]);
        if (queryResult == null) return null;
        final strings = _resultStrings(queryResult);
        if (strings.isEmpty) return null;
        return strings.join('\n');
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
    } catch (_) {
      return null;
    }
  }
}
