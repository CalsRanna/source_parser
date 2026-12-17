import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:wick_engine/legado/js/legado_jsoup.dart';
import 'package:wick_engine/legado/rule/rule_analyzer.dart';
import 'package:xpath_selector/xpath_selector.dart';

const _blockTags = {
  'address',
  'article',
  'aside',
  'blockquote',
  'br',
  'dd',
  'div',
  'dl',
  'dt',
  'fieldset',
  'figcaption',
  'figure',
  'footer',
  'form',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'header',
  'hr',
  'li',
  'main',
  'nav',
  'ol',
  'p',
  'pre',
  'section',
  'table',
  'tbody',
  'td',
  'tfoot',
  'th',
  'thead',
  'tr',
  'ul',
};

String _jsoupText(dom.Element element) {
  final buffer = StringBuffer();
  void walk(dom.Node node) {
    if (node is dom.Text) {
      buffer.write(node.data);
      return;
    }
    if (node is dom.Element) {
      final tag = node.localName?.toLowerCase() ?? '';
      if (tag == 'script' || tag == 'style') return;
      if (tag == 'br') {
        buffer.write('\n');
        return;
      }
      final isBlock = _blockTags.contains(tag);
      if (isBlock) buffer.write(' ');
      for (final child in node.nodes) {
        walk(child);
      }
      if (isBlock) buffer.write(' ');
    }
  }

  for (final child in element.nodes) {
    walk(child);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _ownText(dom.Element element) {
  final buffer = StringBuffer();
  for (final node in element.nodes) {
    if (node is dom.Text) buffer.write(node.data);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Legado 默认模式（JSOUP 语法）的解析器。
///
/// 支持：
/// - `tag.xxx`、`class.xxx`、`id.xxx`、`text.xxx`、`children` 以及任意 CSS 选择器
/// - 以 `@` 串联多级选择，最后一段为 `text` / `textNodes` / `ownText` / `html` /
///   `all` 或任意属性名
/// - 索引与排除：`tag.li.0`、`tag.li.-1`、`tag.li!0`、`tag.li[0, 2:-1]`
/// - `@css:` 开头直接使用 CSS 选择器
/// - `&&`（合并）、`||`（取首个非空）、`%%`（交错合并）组合规则
class AnalyzeByJsoup {
  final dom.Element _element;

  AnalyzeByJsoup(Object doc) : _element = _parse(doc);

  /// 获取元素列表。
  List<dom.Element> getElements(String ruleStr) {
    if (ruleStr.isEmpty) return [];
    final sourceRule = _JsoupSourceRule(ruleStr);
    final ruleAnalyzes = RuleAnalyzer(sourceRule.elementsRule);
    final ruleStrS = ruleAnalyzes.splitRule(const ['&&', '||', '%%']);

    final elementsList = <List<dom.Element>>[];
    if (sourceRule.isCss) {
      for (final ruleStr in ruleStrS) {
        final tempS = _selectCss(_stripCssPrefix(ruleStr));
        elementsList.add(tempS);
        if (tempS.isNotEmpty && ruleAnalyzes.elementsType == '||') break;
      }
    } else {
      for (final ruleStr in ruleStrS) {
        final branch = ruleStr.trim();
        if (branch.isEmpty) continue;
        if (_hasCssPrefix(branch)) {
          final el = _selectCss(_stripCssPrefix(branch));
          elementsList.add(el);
          if (el.isNotEmpty && ruleAnalyzes.elementsType == '||') break;
          continue;
        }
        final rsRule = RuleAnalyzer(branch)..trim();
        final rs = rsRule.splitRule(const ['@']);
        final List<dom.Element> el;
        if (rs.length > 1) {
          var current = <dom.Element>[_element];
          for (final rl in rs) {
            final es = <dom.Element>[];
            final suffix = rl.trim();
            for (final et in current) {
              es.addAll(_ElementsSingle().getElementsSingle(et, suffix));
            }
            current = es;
          }
          el = current;
        } else {
          el = _ElementsSingle().getElementsSingle(_element, branch);
        }
        elementsList.add(el);
        if (el.isNotEmpty && ruleAnalyzes.elementsType == '||') break;
      }
    }

    final elements = <dom.Element>[];
    if (elementsList.isNotEmpty) {
      if (ruleAnalyzes.elementsType == '%%') {
        for (var i = 0; i < elementsList.first.length; i++) {
          for (final es in elementsList) {
            if (i < es.length) elements.add(es[i]);
          }
        }
      } else {
        for (final es in elementsList) {
          elements.addAll(es);
        }
      }
    }
    return elements;
  }

  /// 合并内容列表得到字符串。
  String? getString(String ruleStr) {
    if (ruleStr.isEmpty) return null;
    final list = getStringList(ruleStr);
    if (list.isEmpty) return null;
    if (list.length == 1) return list.first;
    return list.join('\n');
  }

  /// 获取第一个字符串结果，无结果时返回空字符串。
  String getString0(String ruleStr) {
    final list = getStringList(ruleStr);
    return list.isEmpty ? '' : list.first;
  }

  /// 获取所有内容列表。
  List<String> getStringList(String ruleStr) {
    final textS = <String>[];
    if (ruleStr.isEmpty) return textS;

    final sourceRule = _JsoupSourceRule(ruleStr);
    if (sourceRule.elementsRule.isEmpty) {
      final data = _element.text;
      if (data.isNotEmpty) textS.add(data);
      return textS;
    }

    final ruleAnalyzes = RuleAnalyzer(sourceRule.elementsRule);
    final ruleStrS = ruleAnalyzes.splitRule(const ['&&', '||', '%%']);

    final results = <List<String>>[];
    for (final ruleStrX in ruleStrS) {
      final branch = ruleStrX.trim();
      if (branch.isEmpty) continue;
      final List<String>? temp;
      final branchIsCss = sourceRule.isCss || _hasCssPrefix(branch);
      if (branchIsCss) {
        final selectorRule = _stripCssPrefix(branch);
        final lastIndex = selectorRule.lastIndexOf('@');
        if (lastIndex == -1) {
          temp = _getResultLast(_selectCss(selectorRule.trim()), 'html');
        } else {
          temp = _getResultLast(
            _selectCss(selectorRule.substring(0, lastIndex).trim()),
            selectorRule.substring(lastIndex + 1).trim(),
          );
        }
      } else {
        temp = _getResultList(branch);
      }
      if (temp != null && temp.isNotEmpty) {
        results.add(temp);
        if (ruleAnalyzes.elementsType == '||') break;
      }
    }

    if (results.isNotEmpty) {
      if (ruleAnalyzes.elementsType == '%%') {
        for (var i = 0; i < results.first.length; i++) {
          for (final temp in results) {
            if (i < temp.length) textS.add(temp[i]);
          }
        }
      } else {
        for (final temp in results) {
          textS.addAll(temp);
        }
      }
    }
    return textS;
  }

  List<String> _getResultLast(List<dom.Element> elements, String lastRule) {
    final textS = <String>[];
    switch (lastRule) {
      case 'text':
        for (final element in elements) {
          final text = _jsoupText(element);
          if (text.isNotEmpty) textS.add(text);
        }
      case 'textNodes':
        for (final element in elements) {
          final tn = <String>[];
          for (final node in element.nodes) {
            if (node is dom.Text) {
              final text = node.data.trim();
              if (text.isNotEmpty) tn.add(text);
            }
          }
          if (tn.isNotEmpty) textS.add(tn.join('\n'));
        }
      case 'ownText':
        for (final element in elements) {
          final text = _ownText(element);
          if (text.isNotEmpty) textS.add(text);
        }
      case 'html':
        final htmls = <String>[];
        for (final element in elements) {
          final clone = element.clone(true);
          for (final script in clone.querySelectorAll('script')) {
            script.remove();
          }
          for (final style in clone.querySelectorAll('style')) {
            style.remove();
          }
          htmls.add(clone.outerHtml);
        }
        final html = htmls.join();
        if (html.isNotEmpty) textS.add(html);
      case 'all':
        textS.add(elements.map((e) => e.outerHtml).join());
      default:
        for (final element in elements) {
          final value = element.attributes[lastRule] ?? '';
          if (value.trim().isEmpty || textS.contains(value)) continue;
          textS.add(value);
        }
    }
    return textS;
  }

  List<String>? _getResultList(String ruleStr) {
    final trimmed = ruleStr.trim();
    if (trimmed.isEmpty) return null;

    var elements = <dom.Element>[_element];
    final rule = RuleAnalyzer(trimmed)..trim();
    final rules = rule.splitRule(const ['@']);
    final last = rules.length - 1;
    for (var i = 0; i < last; i++) {
      final es = <dom.Element>[];
      final suffix = rules[i].trim();
      for (final elt in elements) {
        es.addAll(_ElementsSingle().getElementsSingle(elt, suffix));
      }
      elements = es;
    }
    if (elements.isEmpty) return null;
    return _getResultLast(elements, rules[last].trim());
  }

  List<dom.Element> _selectCss(String selector) {
    if (selector.isEmpty) return [];
    final trimmed = selector.trim();
    final matched = LegadoJsoupSelector.select(_element, trimmed);
    if (matched.isNotEmpty) return matched;
    // 部分书源在列表项字段上直接写从文档根开始的绝对 CSS 选择器，
    // 例如 `html > body > div.searchbook > ...`。列表项元素已位于
    // 该路径末端，去掉公共 html/body 前缀后从当前元素重新选择。
    final prefix = RegExp(r'^html\s*>\s*body\s*>\s*', caseSensitive: false);
    final match = prefix.firstMatch(trimmed);
    if (match == null) return matched;
    final reduced = trimmed.substring(match.end).trim();
    if (reduced.isEmpty) return matched;
    return LegadoJsoupSelector.select(_element, reduced);
  }

  static bool _hasCssPrefix(String rule) =>
      rule.trim().toLowerCase().startsWith('@css:');

  static dom.Element _parse(Object doc) {
    if (doc is dom.Element) return doc;
    if (doc is dom.Document) return _rootOf(doc);
    if (doc is dom.Node) {
      final parent = doc.parent;
      if (parent is dom.Element) return parent;
      final fragment = doc is dom.DocumentFragment ? doc.outerHtml : '';
      return _rootOf(html_parser.parse(fragment));
    }
    if (doc is XPathNode<dom.Node>) {
      final node = doc.node;
      if (node is dom.Element) return node;
      if (node is dom.Document) return _rootOf(node);
      return _rootOf(html_parser.parse(node.text ?? ''));
    }
    return _rootOf(html_parser.parse(doc.toString()));
  }

  static dom.Element _rootOf(dom.Document document) {
    return document.documentElement ?? dom.Element.tag('html');
  }

  static String _stripCssPrefix(String rule) {
    final trimmed = rule.trim();
    if (trimmed.toLowerCase().startsWith('@css:')) {
      return trimmed.substring(5).trim();
    }
    return trimmed;
  }
}

class _ElementsSingle {
  String split = ' ';
  String beforeRule = '';
  final List<int> indexDefault = [];
  final List<Object> indexes = [];

  List<dom.Element> getElementsSingle(dom.Element temp, String rule) {
    _findIndexSet(rule);
    var elements = _query(temp);
    final len = elements.length;

    if (indexes.isNotEmpty || indexDefault.isNotEmpty) {
      final indexSet = <int>{};
      if (indexes.isEmpty) {
        for (final it in indexDefault) {
          if (it >= 0 && it < len) {
            indexSet.add(it);
          } else if (it < 0 && len >= -it) {
            indexSet.add(it + len);
          }
        }
      } else {
        for (final item in indexes) {
          if (item is _IndexRange) {
            _addRange(indexSet, item, len);
          } else if (item is int) {
            if (item >= 0 && item < len) {
              indexSet.add(item);
            } else if (item < 0 && len >= -item) {
              indexSet.add(item + len);
            }
          }
        }
      }

      if (split == '!') {
        final sorted = indexSet.toList()..sort((a, b) => b.compareTo(a));
        for (final index in sorted) {
          elements.removeAt(index);
        }
      } else if (split == '.') {
        elements = [for (final index in indexSet) elements[index]];
      }
    }
    return elements;
  }

  void _findIndexSet(String rule) {
    final rus = rule.trim();
    if (rus.isEmpty) {
      beforeRule = '';
      return;
    }

    // 与 Legado 一致的 [index...] 写法。
    if (rus.endsWith(']')) {
      var cursor = rus.length - 2;
      while (cursor >= 0 && _isIndexChar(rus[cursor])) {
        cursor--;
      }
      if (cursor >= 0 && rus[cursor] == '[') {
        final inner = rus.substring(cursor + 1, rus.length - 1).trim();
        final exclusion = inner.startsWith('!');
        final body = exclusion ? inner.substring(1) : inner;
        for (final part in body.split(',')) {
          final item = part.trim();
          if (item.isEmpty) continue;
          if (item.contains(':')) {
            final pieces = item.split(':').map((e) => e.trim()).toList();
            int? parseOrNull(String value) =>
                value.isEmpty ? null : int.tryParse(value);
            final start = parseOrNull(pieces[0]);
            final end = pieces.length > 1 ? parseOrNull(pieces[1]) : null;
            final step = pieces.length > 2 && pieces[2].isNotEmpty
                ? int.tryParse(pieces[2]) ?? 1
                : 1;
            indexes.add(_IndexRange(start, end, step));
          } else {
            final value = int.tryParse(item);
            if (value != null) indexes.add(value);
          }
        }
        beforeRule = rus.substring(0, cursor).trimRight();
        split = exclusion ? '!' : '.';
        return;
      }
    }

    // 阅读原有写法：tag.li.0、tag.li.-1:3、tag.li!0:3
    final suffix = RegExp(
      r'([.!])\s*(-?\d+(?:\s*:\s*-?\d+)*)\s*$',
    ).firstMatch(rus);
    if (suffix != null) {
      split = suffix.group(1)!;
      beforeRule = rus.substring(0, suffix.start);
      for (final value in suffix.group(2)!.split(':')) {
        final parsed = int.tryParse(value.trim());
        if (parsed != null) indexDefault.add(parsed);
      }
      return;
    }

    split = ' ';
    beforeRule = rus;
  }

  List<dom.Element> _query(dom.Element temp) {
    final rule = beforeRule.trim();
    if (rule.isEmpty) return temp.children.toList();

    final dotIndex = rule.indexOf('.');
    final head = dotIndex == -1 ? rule : rule.substring(0, dotIndex);
    final rest = dotIndex == -1 ? '' : rule.substring(dotIndex + 1);

    try {
      switch (head) {
        case 'children':
          return temp.children.toList();
        case 'class':
          if (rest.isEmpty) return temp.children.toList();
          final classes = rest
              .split(RegExp(r'\s+'))
              .where((item) => item.isNotEmpty)
              .toList();
          final matched = _inclusive(temp, (e) {
            final ownClasses = e.className
                .split(RegExp(r'\s+'))
                .where((c) => c.isNotEmpty);
            return classes.every(ownClasses.contains);
          });
          return matched;
        case 'tag':
          if (rest.isEmpty) return temp.children.toList();
          if (RegExp(r'[.#\[\]:]').hasMatch(rest)) {
            // 兼容 `tag.h1.title` / `tag.div.foo` 这类带 CSS 修饰的写法。
            return LegadoJsoupSelector.select(temp, rest);
          }
          final tag = rest.toLowerCase();
          return _inclusive(
            temp,
            (e) => (e.localName ?? '').toLowerCase() == tag,
          );
        case 'id':
          if (rest.isEmpty) return temp.children.toList();
          return _inclusive(temp, (e) => e.id == rest);
        case 'text':
          if (rest.isEmpty) return temp.children.toList();
          return _inclusive(temp, (e) => _ownText(e).contains(rest));
        default:
          return LegadoJsoupSelector.select(temp, rule);
      }
    } catch (_) {
      return [];
    }
  }

  static void _addRange(Set<int> indexSet, _IndexRange range, int len) {
    if (len == 0) return;
    var start = range.start ?? 0;
    if (start < 0) start += len;
    var end = range.end ?? (len - 1);
    if (end < 0) end += len;

    if ((start < 0 && end < 0) || (start >= len && end >= len)) {
      return;
    }
    if (start >= len) {
      start = len - 1;
    } else if (start < 0) {
      start = 0;
    }
    if (end >= len) {
      end = len - 1;
    } else if (end < 0) {
      end = 0;
    }

    if (start == end || range.step >= len) {
      indexSet.add(start);
      return;
    }

    var step = range.step;
    if (step <= 0) {
      step = -step < len ? step + len : 1;
    }
    if (step == 0) step = 1;

    if (end > start) {
      for (var i = start; i <= end; i += step) {
        indexSet.add(i);
      }
    } else {
      for (var i = start; i >= end; i -= step) {
        indexSet.add(i);
      }
    }
  }

  static List<dom.Element> _inclusive(
    dom.Element root,
    bool Function(dom.Element) test,
  ) {
    final result = <dom.Element>[];
    void walk(dom.Element element) {
      if (test(element)) result.add(element);
      for (final child in element.children) {
        walk(child);
      }
    }

    walk(root);
    return result;
  }

  static bool _isIndexChar(String c) {
    final unit = c.codeUnitAt(0);
    if (unit >= 0x30 && unit <= 0x39) return true;
    return c == '-' || c == ':' || c == ',' || c == '!' || c == ' ';
  }
}

class _IndexRange {
  final int? start;
  final int? end;
  final int step;

  const _IndexRange(this.start, this.end, this.step);
}

class _JsoupSourceRule {
  bool isCss = false;

  String elementsRule = '';
  _JsoupSourceRule(String ruleStr) {
    if (ruleStr.toLowerCase().startsWith('@css:')) {
      isCss = true;
      elementsRule = ruleStr.substring(5).trim();
    } else {
      elementsRule = ruleStr;
    }
  }
}
