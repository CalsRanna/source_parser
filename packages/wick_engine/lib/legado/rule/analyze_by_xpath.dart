import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:wick_engine/legado/rule/rule_analyzer.dart';
import 'package:xpath_selector/xpath_selector.dart';
import 'package:xpath_selector_html_parser/xpath_selector_html_parser.dart';

/// Legado XPath 模式的解析器（基于 `xpath_selector`）。
class AnalyzeByXPath {
  final XPathNode<dom.Node> _root;

  AnalyzeByXPath(Object doc) : _root = _parse(doc);

  /// 获取元素节点列表。
  List<XPathNode<dom.Node>> getElements(String xPath) {
    if (xPath.isEmpty) return [];
    try {
      final ruleAnalyzes = RuleAnalyzer(xPath);
      final rules = ruleAnalyzes.splitRule(const ['&&', '||', '%%']);

      if (rules.length == 1) {
        return _queryNodes(rules[0]);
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

  /// 获取合并后的字符串，多个结果以换行连接；无结果返回 null。
  String? getString(String rule) {
    if (rule.isEmpty) return null;
    try {
      final ruleAnalyzes = RuleAnalyzer(rule);
      final rules = ruleAnalyzes.splitRule(const ['&&', '||']);
      if (rules.length == 1) {
        final queryResult = _query(rules[0]);
        var strings = queryResult == null
            ? <String>[]
            : _resultStrings(queryResult);
        if (strings.isEmpty) {
          strings = _queryNodes(rules[0]).map(_nodeToString).toList();
        }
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
        if (result.isEmpty) {
          result.addAll(_queryNodes(rules[0]).map(_nodeToString));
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

  /// 兼容 `xpath_selector` 尚未支持的父节点内嵌子谓词写法，例如
  /// `//div[@id='chapterlist']/p[a[contains(@href,'.html') and not(...)]]`。
  /// 先查询满足谓词的子节点，再回溯到其父节点。
  List<XPathNode<dom.Node>> _fallbackNestedParentNodes(String xpath) {
    final trimmed = xpath.trim();
    final match = RegExp(
      r'^(.*)/([A-Za-z0-9_-]+)\[(.+)\]$',
    ).firstMatch(trimmed);
    if (match == null) return const [];
    final base = match.group(1)!;
    final parentTag = match.group(2)!.toLowerCase();
    final predicate = match.group(3)!.trim();
    final childMatch = RegExp(r'^([A-Za-z0-9_-]+)(.*)$').firstMatch(predicate);
    if (childMatch == null) return const [];
    final childTag = childMatch.group(1)!;
    final childPredicate = childMatch.group(2)!;
    final childQuery = '$base//$childTag$childPredicate';
    XPathResult<dom.Node>? childResult;
    try {
      childResult = _root.queryXPath(childQuery);
    } catch (_) {
      return const [];
    }
    final seen = Set<dom.Node>.identity();
    final nodes = <XPathNode<dom.Node>>[];
    for (final childNode in childResult.nodes) {
      dom.Node? current = childNode.node.parent;
      while (current != null) {
        if (current is dom.Element &&
            (current.localName ?? '').toLowerCase() == parentTag) {
          if (seen.add(current)) nodes.add(HtmlNodeTree(current));
          break;
        }
        current = current.parent;
      }
    }
    return nodes;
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

  List<XPathNode<dom.Node>> _queryNodes(String xpath) {
    final primary = _query(xpath)?.nodes ?? const <XPathNode<dom.Node>>[];
    if (primary.isNotEmpty) return primary;
    return _fallbackNestedParentNodes(xpath);
  }

  static String _nodeToString(XPathNode<dom.Node> node) {
    final value = node.node;
    if (value is dom.Element) return value.outerHtml;
    if (value is dom.Text) return value.data;
    if (value is dom.Comment) return value.data ?? '';
    return value.toString();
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

  static XPathNode<dom.Node> _parse(Object doc) {
    if (doc is XPathNode<dom.Node>) return doc;
    if (doc is dom.Node) return HtmlNodeTree(doc);
    final html = _normalizeSourceHtml(doc.toString());
    final document = html_parser.parse(html);
    return HtmlNodeTree(document);
  }

  static List<String> _resultStrings(XPathResult<dom.Node> result) {
    if (result.attrs.isNotEmpty) {
      return result.attrs.whereType<String>().toList();
    }
    return result.nodes.map(_nodeToString).toList();
  }
}
