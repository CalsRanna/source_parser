import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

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

String _elementText(dom.Element element) {
  final buffer = StringBuffer();
  void walk(dom.Node node) {
    if (node is dom.Text) {
      buffer.write(node.data);
      return;
    }
    if (node is dom.Element) {
      final tag = (node.localName ?? '').toLowerCase();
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

// ---------------------------------------------------------------------------
// Jsoup / CSS 选择器兼容实现
// ---------------------------------------------------------------------------

String _ownText(dom.Element element) {
  final buffer = StringBuffer();
  for (final node in element.nodes) {
    if (node is dom.Text) buffer.write(node.data);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// 供 JS 书源使用的 `Packages.org.jsoup` 兼容实现。
///
/// 解析与 DOM 存储由 Dart 侧维护，JS 侧只持有节点编号并通过宿主调用
/// 访问元素；这样可以把结果还原为真正的 `dom.Element`，继续交给
/// [AnalyzeByJsoup] 执行后续规则。
class LegadoJsoupEngine {
  final Map<int, _JsoupNode> _nodes = {};
  final Expando<int> _ids = Expando<int>();
  final Map<dom.Document, String> _docBase = {};
  int _nextId = 1;

  Object? call(String method, List<Object?> args) {
    switch (method) {
      case 'parse':
        final html = args.isEmpty ? '' : (args[0]?.toString() ?? '');
        final baseUrl = _str(args, 1);
        final doc = html_parser.parse(html);
        final effectiveBase = baseUrl.isNotEmpty ? baseUrl : _documentBase(doc);
        final id = _register(doc, baseUri: effectiveBase);
        _docBase[doc] = effectiveBase;
        return id;
      case 'unescapeEntities':
        return unescapeEntities(_str(args, 0));
      case 'select':
        return _select(_int(args, 0), _str(args, 1));
      case 'selectFirst':
        final ids = _select(_int(args, 0), _str(args, 1));
        return ids.isEmpty ? null : ids.first;
      case 'text':
        return _withNode(args, (node) => _nodeText(node));
      case 'ownText':
        return _withNode(args, (node) {
          return node is dom.Element ? _ownText(node) : _nodeText(node);
        });
      case 'wholeText':
        return _withNode(args, (node) => _wholeText(node));
      case 'html':
        return _withNode(args, (node) {
          if (node is dom.Document) {
            return node.documentElement?.innerHtml ?? '';
          }
          if (node is dom.Element) return node.innerHtml;
          return node.text ?? '';
        });
      case 'outerHtml':
        return _withNode(args, (node) {
          if (node is dom.Document) {
            return node.documentElement?.outerHtml ?? '';
          }
          if (node is dom.Element) return node.outerHtml;
          return node.text ?? '';
        });
      case 'attr':
        return _withNode(args, (node) {
          if (node is! dom.Element) return '';
          final name = _str(args, 1);
          if (name.toLowerCase().startsWith('abs:')) {
            final raw = _attr(node, name.substring(4));
            if (raw == null) return '';
            return _resolveUrl(node, raw);
          }
          return _attr(node, name) ?? '';
        });
      case 'hasAttr':
        return _withNode(args, (node) {
          if (node is! dom.Element) return false;
          var name = _str(args, 1);
          if (name.toLowerCase().startsWith('abs:')) name = name.substring(4);
          return _attr(node, name) != null;
        });
      case 'hasClass':
        return _withNode(args, (node) {
          if (node is! dom.Element) return false;
          return node.classes.contains(_str(args, 1));
        });
      case 'id':
        return _withNode(args, (node) {
          return node is dom.Element ? node.id : '';
        });
      case 'className':
        return _withNode(args, (node) {
          if (node is! dom.Element) return '';
          return node.className;
        });
      case 'tagName':
        return _withNode(args, (node) {
          if (node is dom.Element) {
            return (node.localName ?? '').toLowerCase();
          }
          return '#document';
        });
      case 'val':
        return _withNode(args, (node) {
          if (node is! dom.Element) return '';
          final tag = (node.localName ?? '').toLowerCase();
          if (tag == 'input') return _attr(node, 'value') ?? '';
          if (tag == 'textarea') return _ownText(node);
          if (tag == 'select') {
            final options = node.querySelectorAll('option');
            for (final option in options) {
              if (_attr(option, 'selected') != null) {
                return _attr(option, 'value') ?? _ownText(option);
              }
            }
            if (options.isNotEmpty) {
              return _attr(options.first, 'value') ?? _ownText(options.first);
            }
            return '';
          }
          if (tag == 'option') {
            return _attr(node, 'value') ?? _ownText(node);
          }
          return _attr(node, 'value') ?? '';
        });
      case 'classNames':
        return _withNode(args, (node) {
          if (node is! dom.Element) return <String>[];
          return node.classes.toList();
        });
      case 'append':
        _withNode(args, (node) {
          if (node is! dom.Element) return null;
          final fragment = html_parser.parseFragment(
            _str(args, 1),
            container: (node.localName ?? 'div').toLowerCase(),
          );
          node.nodes.addAll(fragment.nodes);
          return null;
        });
        return null;
      case 'clone':
        return _withNode(args, (node) {
          final deep = args.length > 1 ? args[1] != false : true;
          if (node is dom.Element) {
            return _register(node.clone(deep));
          }
          if (node is dom.Document) {
            return _register(node.clone(deep));
          }
          return null;
        });
      case 'children':
        return _withNode(args, (node) {
          if (node is dom.Element) return _registerAll(node.children);
          if (node is dom.Document && node.documentElement != null) {
            return _registerAll([node.documentElement!]);
          }
          return <int>[];
        });
      case 'child':
        return _withNode(args, (node) {
          if (node is! dom.Element) return null;
          final index = _int(args, 1) ?? 0;
          if (index < 0 || index >= node.children.length) return null;
          return _register(node.children[index]);
        });
      case 'parent':
        return _withNode(args, (node) {
          final parent = node.parentNode;
          return parent is dom.Element ? _register(parent) : null;
        });
      case 'parents':
        return _withNode(args, (node) {
          final result = <int>[];
          var parent = node.parentNode;
          while (parent is dom.Element) {
            result.add(_register(parent));
            parent = parent.parentNode;
          }
          return result;
        });
      case 'siblingElements':
        return _withNode(args, (node) {
          final parent = node.parentNode;
          if (parent is! dom.Element) return <int>[];
          return _registerAll(
            parent.children.where((child) => !identical(child, node)),
          );
        });
      case 'nextElementSibling':
        return _withNode(args, (node) {
          if (node is dom.Element) {
            final next = node.nextElementSibling;
            return next == null ? null : _register(next);
          }
          return null;
        });
      case 'previousElementSibling':
        return _withNode(args, (node) {
          if (node is dom.Element) {
            final prev = node.previousElementSibling;
            return prev == null ? null : _register(prev);
          }
          return null;
        });
      case 'nextSibling':
      case 'previousSibling':
        return _withNode(args, (node) {
          final parent = node.parentNode;
          if (parent == null) return null;
          final siblings = parent.nodes;
          final index = siblings.indexWhere((item) => identical(item, node));
          if (index < 0) return null;
          final target = index + (method == 'nextSibling' ? 1 : -1);
          if (target < 0 || target >= siblings.length) return null;
          final sibling = siblings[target];
          if (sibling is dom.Element) return _register(sibling);
          return null;
        });
      case 'remove':
        _withNode(args, (node) {
          if (node is dom.Element) node.remove();
          return null;
        });
        return null;
      case 'empty':
        _withNode(args, (node) {
          if (node is dom.Element) node.nodes.clear();
          return null;
        });
        return null;
      case 'getElementsByTag':
        return _find(args, (el) => _tagOf(el) == _str(args, 1).toLowerCase());
      case 'getElementsByClass':
        return _find(args, (el) => el.classes.contains(_str(args, 1)));
      case 'getElementsByAttribute':
        return _find(args, (el) => _attr(el, _str(args, 1)) != null);
      case 'getElementsByAttributeValue':
        return _find(args, (el) {
          final value = _attr(el, _str(args, 1));
          if (value == null) return false;
          return value == _str(args, 2);
        });
      case 'getElementsContainingText':
        return _find(
          args,
          (el) => _textOf(el).contains(_str(args, 1).toLowerCase()),
        );
      case 'getElementsContainingOwnText':
        return _find(
          args,
          (el) => _ownOf(el).contains(_str(args, 1).toLowerCase()),
        );
      case 'getElementById':
        final target = _str(args, 1);
        final found = _find(args, (el) => el.id == target);
        return _asList(found).isEmpty ? null : _asList(found).first;
      case 'title':
        return _withNode(args, (node) {
          final doc = node is dom.Document ? node : _ownerDocument(node);
          if (doc == null) return '';
          final title = doc.querySelector('title');
          return title == null ? '' : _ownText(title);
        });
      case 'baseUri':
        final node = _node(_int(args, 0));
        if (node == null) return '';
        return _baseUriOf(node);
      default:
        throw UnsupportedError('jsoup.$method 暂不支持');
    }
  }

  /// 把 DOM 节点登记为 JS 侧可引用的编号。
  int registerNode(dom.Node node, {String? baseUri}) {
    return _register(node, baseUri: baseUri);
  }

  /// 把 JS 返回的节点标记还原成真实 DOM 节点（支持列表与嵌套对象）。
  Object? resolveValue(Object? value) {
    if (value is Map) {
      if (value['__legado_javastring__'] == true) {
        return value['_value']?.toString() ?? '';
      }
      if (value['__legado_javacharset__'] == true) {
        return value['_name']?.toString() ?? '';
      }
      if (value['__legado_javabiginteger__'] == true) {
        return value['_decimal']?.toString() ?? '0';
      }
      if (value['__legado_javastringbuilder__'] == true) {
        return value['_value']?.toString() ?? '';
      }
      if (value['__legado_javalist__'] == true) {
        return resolveValue(value['_items']);
      }
      if (value['__legado_javamap__'] == true) {
        final raw = value['_map'];
        if (raw is Map) {
          return raw.map(
            (key, item) => MapEntry(key.toString(), resolveValue(item)),
          );
        }
        return const <String, Object?>{};
      }
      final kind = value['__legado_jsoup_kind__'];
      if (kind != null) {
        final rawId = value['__legado_jsoup_id__'];
        final id = rawId is num ? rawId.toInt() : int.tryParse('$rawId');
        final node = _nodes[id]?.node;
        return node;
      }
      final result = <String, Object?>{};
      value.forEach((key, item) {
        result[key.toString()] = resolveValue(item);
      });
      return result;
    }
    if (value is List) return value.map(resolveValue).toList();
    return value;
  }

  /// 若 [value] 是 DOM 节点则登记为编号，否则返回 null。
  int? tryRegisterNode(Object? value) {
    if (value is dom.Node) return registerNode(value);
    return null;
  }

  String _baseUriOf(dom.Node node) {
    var current = node;
    while (true) {
      if (current is dom.Document) {
        return _docBase[current] ?? '';
      }
      final stored = _ids[current];
      if (stored != null && _nodes.containsKey(stored)) {
        final base = _nodes[stored]!.baseUri;
        if (base.isNotEmpty) return base;
      }
      final parent = current.parentNode;
      if (parent == null) return '';
      current = parent;
    }
  }

  List<int> _find(
    List<Object?> args,
    bool Function(dom.Element element) predicate,
  ) {
    final node = _node(_int(args, 0));
    if (node == null) return const [];
    final root = node is dom.Element
        ? node
        : (node is dom.Document ? node.documentElement : null);
    if (root == null) return const [];
    final result = <dom.Element>[];
    void walk(dom.Element element) {
      if (predicate(element)) result.add(element);
      for (final child in element.children) {
        walk(child);
      }
    }

    walk(root);
    return _registerAll(result);
  }

  dom.Node? _node(int? id) => id == null ? null : _nodes[id]?.node;

  String _nodeText(dom.Node node) {
    if (node is dom.Element) return _elementText(node);
    if (node is dom.Document) {
      final root = node.documentElement;
      return root == null ? '' : _elementText(root);
    }
    return node.text?.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
  }

  int _register(dom.Node node, {String? baseUri}) {
    final existing = _ids[node];
    if (existing != null && _nodes.containsKey(existing)) {
      if (baseUri != null && baseUri.isNotEmpty) {
        _nodes[existing]!.baseUri = baseUri;
      }
      return existing;
    }
    final id = _nextId++;
    _ids[node] = id;
    _nodes[id] = _JsoupNode(node, baseUri ?? _baseUriOf(node));
    return id;
  }

  List<int> _registerAll(Iterable<dom.Element> elements) {
    return elements.map((el) => _register(el)).toList();
  }

  String _resolveUrl(dom.Element element, String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final base = _baseUriOf(element);
    if (base.isEmpty) return trimmed;
    try {
      return Uri.parse(base).resolve(trimmed).toString();
    } catch (_) {
      return trimmed;
    }
  }

  List<int> _select(int? id, String selector) {
    final node = _node(id);
    if (node == null || selector.trim().isEmpty) return const [];
    dom.Element? root;
    if (node is dom.Element) {
      root = node;
    } else if (node is dom.Document) {
      root = node.documentElement;
    }
    if (root == null) return const [];
    final elements = LegadoJsoupSelector.select(
      root,
      selector,
      includeSelf: true,
    );
    return _registerAll(elements);
  }

  String _wholeText(dom.Node node) {
    if (node is dom.Document) {
      final root = node.documentElement;
      return root == null ? '' : _wholeText(root);
    }
    if (node is dom.Element) {
      final buffer = StringBuffer();
      void walk(dom.Node current) {
        if (current is dom.Text) {
          buffer.write(current.data);
          return;
        }
        if (current is dom.Element) {
          final tag = _tagOf(current);
          if (tag == 'script' || tag == 'style') return;
          if (tag == 'br') {
            buffer.write('\n');
            return;
          }
          for (final child in current.nodes) {
            walk(child);
          }
        }
      }

      for (final child in node.nodes) {
        walk(child);
      }
      return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    }
    return node.text ?? '';
  }

  Object? _withNode(List<Object?> args, Object? Function(dom.Node node) fn) {
    final node = _node(_int(args, 0));
    if (node == null) return null;
    return fn(node);
  }

  /// 把 HTML 文本按 HTML 规则解码实体。
  static String unescapeEntities(String input) {
    if (input.isEmpty || !input.contains('&')) return input;
    final safe = input.replaceAll(
      RegExp(r'</textarea', caseSensitive: false),
      '&lt;/textarea',
    );
    try {
      final fragment = html_parser.parseFragment(
        '<textarea>$safe</textarea>',
      );
      final textarea = fragment.querySelector('textarea');
      return textarea?.text ?? input;
    } catch (_) {
      return input;
    }
  }

  static List<int> _asList(Object? value) {
    if (value is List) {
      return value
          .map((item) => item is int ? item : int.tryParse('$item'))
          .whereType<int>()
          .toList();
    }
    return const [];
  }

  static String? _attr(dom.Element element, String name) {
    final lower = name.toLowerCase();
    for (final entry in element.attributes.entries) {
      if (entry.key.toString().toLowerCase() == lower) return entry.value;
    }
    return null;
  }

  static String _documentBase(dom.Document doc) {
    final base = doc.querySelector('base[href]');
    if (base == null) return '';
    return _attr(base, 'href') ?? '';
  }

  static String _elementText(dom.Element element) {
    final buffer = StringBuffer();
    void walk(dom.Node node) {
      if (node is dom.Text) {
        buffer.write(node.data);
        return;
      }
      if (node is dom.Element) {
        final tag = _tagOf(node);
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

  static int? _int(List<Object?> args, int index) {
    if (index >= args.length) return null;
    final value = args[index];
    if (value is num) return value.toInt();
    return int.tryParse('$value');
  }

  static dom.Document? _ownerDocument(dom.Node node) {
    var current = node;
    while (true) {
      if (current is dom.Document) return current;
      final parent = current.parentNode;
      if (parent == null) return null;
      current = parent;
    }
  }

  static String _ownOf(dom.Element element) => _ownText(element).toLowerCase();

  static String _ownText(dom.Element element) {
    final buffer = StringBuffer();
    for (final node in element.nodes) {
      if (node is dom.Text) buffer.write(node.data);
    }
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _str(List<Object?> args, int index) {
    if (index >= args.length) return '';
    final value = args[index];
    return value == null ? '' : value.toString();
  }

  static String _tagOf(dom.Element element) {
    return (element.localName ?? '').toLowerCase();
  }

  static String _textOf(dom.Element element) =>
      _elementText(element).toLowerCase();
}

/// 支持 Jsoup 扩展伪类（`:contains`、`:matches`、`:has`、`:eq` 等）的选择器。
class LegadoJsoupSelector {
  static bool matches(dom.Element element, String selector) {
    try {
      final groups = _SelectorParser(selector).parse();
      return groups.any((group) => _matchesComplex(element, group, null));
    } catch (_) {
      return false;
    }
  }

  static List<dom.Element> select(
    dom.Element root,
    String selector, {
    bool includeSelf = true,
  }) {
    late final List<_ComplexSelector> groups;
    try {
      groups = _SelectorParser(selector).parse();
    } catch (_) {
      return const [];
    }
    if (groups.isEmpty) return const [];
    final candidates = <dom.Element>[];
    if (includeSelf) candidates.add(root);
    void walk(dom.Node node) {
      for (final child in node.nodes) {
        if (child is dom.Element) {
          candidates.add(child);
          walk(child);
        }
      }
    }

    walk(root);

    final candidateSet = Set<dom.Element>.identity()..addAll(candidates);
    // 字段级规则可能使用从文档根开始的绝对选择器（如
    // `#list > ul.xbk > li > a`），而当前 root 是该列表项元素。
    // 将 root 的祖先也纳入匹配池，使祖先组合器可匹配真实 DOM，
    // 最终结果仍只保留 root 子树内的候选元素。
    final pool = List<dom.Element>.from(candidates);
    var ancestor = root.parent;
    while (ancestor is dom.Element) {
      pool.add(ancestor);
      ancestor = ancestor.parent;
    }
    final results = <dom.Element>[];
    final seen = Set<dom.Element>.identity();
    for (final group in groups) {
      for (final element in _selectGroup(pool, root, group)) {
        if (!candidateSet.contains(element)) continue;
        if (seen.add(element)) results.add(element);
      }
    }
    return results;
  }

  static List<dom.Element> _selectGroup(
    List<dom.Element> candidates,
    dom.Element root,
    _ComplexSelector group,
  ) {
    if (group.parts.isEmpty) return const [];
    Set<dom.Element>? previous;
    for (var i = 0; i < group.parts.length; i++) {
      final part = group.parts[i];
      final matched = <dom.Element>[];
      for (final element in candidates) {
        if (!_matchesCompound(element, part.compound)) continue;
        if (i == 0) {
          if (!_matchesLeading(element, root, group.leading)) continue;
        } else if (!_isRelatedTo(element, part.combinator, previous!)) {
          continue;
        }
        matched.add(element);
      }
      var filtered = matched;
      for (final filter in part.compound.indexFilters) {
        filtered = filter.apply(filtered);
      }
      final allowed = Set<dom.Element>.identity();
      allowed.addAll(filtered);
      previous = allowed;
    }
    final allowed = previous ?? const <dom.Element>{};
    return candidates.where(allowed.contains).toList();
  }

  static bool _matchesLeading(
    dom.Element element,
    dom.Element root,
    _Combinator leading,
  ) {
    switch (leading) {
      case _Combinator.descendant:
        return true;
      case _Combinator.child:
        return identical(element.parent, root);
      case _Combinator.adjacent:
      case _Combinator.sibling:
        return false;
    }
  }

  static bool _isRelatedTo(
    dom.Element element,
    _Combinator combinator,
    Set<dom.Element> previous,
  ) {
    switch (combinator) {
      case _Combinator.descendant:
        var parent = element.parent;
        while (parent is dom.Element) {
          if (previous.contains(parent)) return true;
          parent = parent.parent;
        }
        return false;
      case _Combinator.child:
        final parent = element.parent;
        return parent is dom.Element && previous.contains(parent);
      case _Combinator.adjacent:
        final prev = element.previousElementSibling;
        return prev != null && previous.contains(prev);
      case _Combinator.sibling:
        var prev = element.previousElementSibling;
        while (prev != null) {
          if (previous.contains(prev)) return true;
          prev = prev.previousElementSibling;
        }
        return false;
    }
  }

  static bool _isDescendantOf(dom.Element element, dom.Element ancestor) {
    var current = element.parent;
    while (current is dom.Element) {
      if (identical(current, ancestor)) return true;
      current = current.parent;
    }
    return false;
  }

  static bool _matchesComplex(
    dom.Element element,
    _ComplexSelector selector,
    dom.Element? scope,
  ) {
    if (selector.parts.isEmpty) return false;
    return _matchPart(
        element, selector.parts, selector.parts.length - 1, scope);
  }

  static bool _matchesCompound(dom.Element element, _Compound compound) {
    for (final selector in compound.simples) {
      if (!selector.matches(element)) return false;
    }
    return true;
  }

  static bool _matchesHas(
    dom.Element element,
    List<_ComplexSelector> groups,
  ) {
    final descendants = <dom.Element>[];
    void walk(dom.Element current) {
      for (final child in current.children) {
        descendants.add(child);
        walk(child);
      }
    }

    walk(element);
    for (final group in groups) {
      if (group.leading == _Combinator.child && group.parts.length == 1) {
        for (final child in element.children) {
          if (_matchesCompound(child, group.parts.first.compound)) {
            return true;
          }
        }
        continue;
      }
      for (final descendant in descendants) {
        if (_matchesComplex(descendant, group, element)) return true;
      }
    }
    return false;
  }

  static bool _matchPart(
    dom.Element element,
    List<_Part> parts,
    int index,
    dom.Element? scope,
  ) {
    final part = parts[index];
    if (!_matchesCompound(element, part.compound)) return false;
    if (index == 0) return true;
    switch (part.combinator) {
      case _Combinator.descendant:
        var parent = element.parent;
        while (parent is dom.Element) {
          if (_matchPart(parent, parts, index - 1, scope)) return true;
          if (scope != null && identical(parent, scope)) break;
          parent = parent.parent;
        }
        return false;
      case _Combinator.child:
        final parent = element.parent;
        if (parent is! dom.Element) return false;
        if (scope != null &&
            !identical(parent, scope) &&
            !_isDescendantOf(parent, scope)) {
          return false;
        }
        return _matchPart(parent, parts, index - 1, scope);
      case _Combinator.adjacent:
        final prev = element.previousElementSibling;
        if (prev == null) return false;
        return _matchPart(prev, parts, index - 1, scope);
      case _Combinator.sibling:
        var prev = element.previousElementSibling;
        while (prev != null) {
          if (_matchPart(prev, parts, index - 1, scope)) return true;
          prev = prev.previousElementSibling;
        }
        return false;
    }
  }
}

enum _Combinator { descendant, child, adjacent, sibling }

class _ComplexSelector {
  final _Combinator leading;

  final List<_Part> parts;
  _ComplexSelector(this.leading, this.parts);
}

class _Compound {
  final List<_SimpleSelector> simples = [];
  final List<_IndexFilter> indexFilters = [];
}

class _IndexFilter {
  final _IndexFilterKind kind;

  final int value;
  _IndexFilter(this.kind, [this.value = 0]);

  List<dom.Element> apply(List<dom.Element> input) {
    switch (kind) {
      case _IndexFilterKind.first:
        return input.isEmpty ? const [] : [input.first];
      case _IndexFilterKind.last:
        return input.isEmpty ? const [] : [input.last];
      case _IndexFilterKind.eq:
        var index = value;
        if (index < 0) index = input.length + index;
        if (index < 0 || index >= input.length) return const [];
        return [input[index]];
      case _IndexFilterKind.lt:
        var end = value;
        if (end < 0) end = input.length + end;
        if (end <= 0) return const [];
        if (end > input.length) end = input.length;
        return input.sublist(0, end);
      case _IndexFilterKind.gt:
        var start = value + 1;
        if (start < 0) start = 0;
        if (start >= input.length) return const [];
        return input.sublist(start);
    }
  }
}

enum _IndexFilterKind { eq, lt, gt, first, last }

// ---------------------------------------------------------------------------
// DOM 文本/属性工具
// ---------------------------------------------------------------------------

class _JsoupDom {
  static String? attr(dom.Element element, String name) {
    final lower = name.toLowerCase();
    for (final entry in element.attributes.entries) {
      if (entry.key.toString().toLowerCase() == lower) return entry.value;
    }
    return null;
  }

  static int childIndex(dom.Element element) {
    final parent = element.parent;
    if (parent == null) return 0;
    final index = parent.children.indexWhere((el) => identical(el, element));
    return index < 0 ? 0 : index;
  }

  static RegExp? compileRegex(String pattern, [bool forceCi = false]) {
    var text = pattern;
    var caseSensitive = !forceCi;
    var dotAll = false;
    var multiLine = false;
    final leading = RegExp(r'^\(\?([a-zA-Z]+)\)').firstMatch(text);
    if (leading != null) {
      final flags = leading.group(1)!.toLowerCase();
      if (flags.contains('i')) caseSensitive = false;
      if (flags.contains('s')) dotAll = true;
      if (flags.contains('m')) multiLine = true;
      text = text.substring(leading.end);
    }
    try {
      return RegExp(
        text,
        caseSensitive: caseSensitive,
        dotAll: dotAll,
        multiLine: multiLine,
      );
    } catch (_) {
      // Java 风格内联标记：退化为去掉 (?i) 后重试。
      try {
        final fallback = text.replaceAll('(?i)', '');
        return RegExp(
          fallback,
          caseSensitive: fallback == text ? caseSensitive : false,
          dotAll: dotAll,
          multiLine: multiLine,
        );
      } catch (_) {
        return null;
      }
    }
  }

  static String dataOf(dom.Element element) {
    final buffer = StringBuffer();
    void walk(dom.Node node) {
      if (node is dom.Text) {
        buffer.write(node.data);
        return;
      }
      if (node is dom.Element) {
        for (final child in node.nodes) {
          walk(child);
        }
      }
    }

    for (final child in element.nodes) {
      walk(child);
    }
    return buffer.toString();
  }

  static bool equals(String a, String b, bool ci) =>
      ci ? a.toLowerCase() == b.toLowerCase() : a == b;

  static bool equalsContains(String a, String b, bool ci) {
    final left = ci ? a.toLowerCase() : a;
    final right = ci ? b.toLowerCase() : b;
    return left.contains(right);
  }

  static bool equalsPrefix(String a, String b, bool ci) {
    final left = ci ? a.toLowerCase() : a;
    final right = ci ? b.toLowerCase() : b;
    return left.startsWith(right);
  }

  static bool equalsSuffix(String a, String b, bool ci) {
    final left = ci ? a.toLowerCase() : a;
    final right = ci ? b.toLowerCase() : b;
    return left.endsWith(right);
  }

  static bool isEmpty(dom.Element element) {
    for (final node in element.nodes) {
      if (node is dom.Element) return false;
      if (node is dom.Text && node.data.isNotEmpty) return false;
    }
    return true;
  }

  static String ownTextOf(dom.Element element) => _ownText(element);

  static int siblingCount(dom.Element element) {
    final parent = element.parent;
    if (parent == null) return 1;
    return parent.children.length;
  }

  static String textOf(dom.Element element) => _elementText(element);

  static int typeIndex(dom.Element element) {
    final parent = element.parent;
    if (parent == null) return 0;
    final tag = (element.localName ?? '').toLowerCase();
    var index = 0;
    for (final child in parent.children) {
      if (identical(child, element)) return index;
      if ((child.localName ?? '').toLowerCase() == tag) index++;
    }
    return index;
  }

  static int typeSiblingCount(dom.Element element) {
    final parent = element.parent;
    if (parent == null) return 1;
    final tag = (element.localName ?? '').toLowerCase();
    return parent.children
        .where((child) => (child.localName ?? '').toLowerCase() == tag)
        .length;
  }

  static String wholeTextOf(dom.Element element) {
    final buffer = StringBuffer();
    void walk(dom.Node node) {
      if (node is dom.Text) {
        buffer.write(node.data);
        return;
      }
      if (node is dom.Element) {
        final tag = (node.localName ?? '').toLowerCase();
        if (tag == 'script' || tag == 'style') return;
        if (tag == 'br') {
          buffer.write('\n');
          return;
        }
        for (final child in node.nodes) {
          walk(child);
        }
      }
    }

    for (final child in element.nodes) {
      walk(child);
    }
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String wholeOwnTextOf(dom.Element element) {
    final buffer = StringBuffer();
    for (final node in element.nodes) {
      if (node is dom.Text) buffer.write(node.data);
    }
    return buffer.toString();
  }
}

class _JsoupNode {
  final dom.Node node;

  String baseUri;
  _JsoupNode(this.node, this.baseUri);
}

class _NthExpression {
  final int a;

  final int b;
  _NthExpression(this.a, this.b);

  bool matches(int index) {
    if (a == 0) return index == b;
    final diff = index - b;
    if (diff % a != 0) return false;
    return diff ~/ a >= 0;
  }

  static _NthExpression parse(String raw) {
    final text = raw.replaceAll(RegExp(r'\s+'), '').toLowerCase();
    if (text == 'odd') return _NthExpression(2, 1);
    if (text == 'even') return _NthExpression(2, 0);
    if (text == 'n') return _NthExpression(1, 0);
    if (text == '-n') return _NthExpression(-1, 0);
    final match = RegExp(r'^([+-]?\d*)n([+-]\d+)?$').firstMatch(text);
    if (match != null) {
      final aText = match.group(1) ?? '';
      final a = aText.isEmpty || aText == '+'
          ? 1
          : (aText == '-' ? -1 : int.parse(aText));
      final b = int.tryParse(match.group(2) ?? '') ?? 0;
      return _NthExpression(a, b);
    }
    final single = int.tryParse(text);
    if (single != null) return _NthExpression(0, single);
    return _NthExpression(0, -1);
  }
}

class _Part {
  final _Combinator combinator;

  final _Compound compound;
  _Part(this.combinator, this.compound);
}

class _SelectorParser {
  final String source;

  int position = 0;
  final List<_IndexFilter> _pendingIndexFilters = [];

  _SelectorParser(this.source);

  List<_ComplexSelector> parse() {
    final result = <_ComplexSelector>[];
    _skipWhitespace();
    while (position < source.length) {
      if (source[position] == ',') {
        position++;
        _skipWhitespace();
        continue;
      }
      result.add(_parseComplex());
      _skipWhitespace();
      if (position < source.length && source[position] == ',') {
        position++;
        _skipWhitespace();
      } else if (position < source.length) {
        throw FormatException('无效选择器: $source');
      }
    }
    return result;
  }

  _SimpleSelector _buildAttributeSelector(String content) {
    var index = 0;
    void skipWs() {
      while (index < content.length && _isWhitespace(content[index])) {
        index++;
      }
    }

    skipWs();
    final nameStart = index;
    while (index < content.length &&
        !_isWhitespace(content[index]) &&
        !r'~|^$*!='.contains(content[index])) {
      index++;
    }
    final name = content.substring(nameStart, index);
    if (name.isEmpty) throw FormatException('无效属性选择器: $content');
    skipWs();
    if (index >= content.length) {
      return _SimpleSelector(
        (el) => _JsoupDom.attr(el, name) != null,
      );
    }
    String? operator;
    if (index + 1 < content.length && content[index + 1] == '=') {
      final first = content[index];
      if (r'~|^$*!'.contains(first)) {
        operator = '$first=';
        index += 2;
      } else if (first == '=') {
        operator = '=';
        index++;
      }
    } else if (content[index] == '=') {
      operator = '=';
      index++;
    }
    if (operator == null) throw FormatException('无效属性选择器: $content');
    skipWs();
    String value;
    if (index < content.length &&
        (content[index] == '"' || content[index] == "'")) {
      final quote = content[index++];
      final buffer = StringBuffer();
      while (index < content.length && content[index] != quote) {
        if (content[index] == r'\' && index + 1 < content.length) {
          index++;
          buffer.write(content[index]);
          index++;
        } else {
          buffer.write(content[index]);
          index++;
        }
      }
      if (index >= content.length) {
        throw FormatException('无效属性选择器: $content');
      }
      index++;
      value = buffer.toString();
    } else {
      final start = index;
      while (index < content.length && !_isWhitespace(content[index])) {
        index++;
      }
      value = content.substring(start, index);
    }
    skipWs();
    var caseInsensitive = false;
    if (index < content.length) {
      final flag = content[index].toLowerCase();
      if (flag == 'i') {
        caseInsensitive = true;
        index++;
        skipWs();
      }
    }
    if (index != content.length) {
      throw FormatException('无效属性选择器: $content');
    }
    final op = operator;
    final expected = value;
    final ci = caseInsensitive;
    return _SimpleSelector((el) {
      final actual = _JsoupDom.attr(el, name);
      if (op == '!=') {
        if (actual == null) return true;
        return !_JsoupDom.equals(actual, expected, ci);
      }
      if (actual == null) return false;
      switch (op) {
        case '=':
          return _JsoupDom.equals(actual, expected, ci);
        case '^=':
          return _JsoupDom.equalsPrefix(actual, expected, ci);
        case r'$=':
          return _JsoupDom.equalsSuffix(actual, expected, ci);
        case '*=':
          return _JsoupDom.equalsContains(actual, expected, ci);
        case '|=':
          return _JsoupDom.equals(actual, expected, ci) ||
              _JsoupDom.equalsPrefix(actual, '$expected-', ci);
        case '~=':
          final regex = _JsoupDom.compileRegex(expected, ci);
          return regex?.hasMatch(actual) ?? false;
        default:
          return false;
      }
    });
  }

  _SimpleSelector? _indexPseudo(_IndexFilterKind kind, [int value = 0]) {
    _pendingIndexFilters.add(_IndexFilter(kind, value));
    return null;
  }

  _SimpleSelector _parseAttributeSelector() {
    position++; // [
    final start = position;
    var depth = 1;
    String? quote;
    var escaped = false;
    while (position < source.length) {
      final char = source[position];
      if (escaped) {
        escaped = false;
        position++;
        continue;
      }
      if (char == r'\') {
        escaped = true;
        position++;
        continue;
      }
      if (quote != null) {
        if (char == quote) quote = null;
        position++;
        continue;
      }
      if (char == '"' || char == "'") {
        quote = char;
        position++;
        continue;
      }
      if (char == '[') {
        depth++;
        position++;
        continue;
      }
      if (char == ']') {
        depth--;
        if (depth == 0) break;
        position++;
        continue;
      }
      position++;
    }
    if (position >= source.length) {
      throw FormatException('无效属性选择器: $source');
    }
    final content = source.substring(start, position);
    position++; // ]
    return _buildAttributeSelector(content);
  }

  _Combinator _parseCombinator() {
    final char = source[position++];
    switch (char) {
      case '>':
        return _Combinator.child;
      case '+':
        return _Combinator.adjacent;
      case '~':
        return _Combinator.sibling;
      default:
        return _Combinator.descendant;
    }
  }

  _ComplexSelector _parseComplex() {
    _skipWhitespace();
    var leading = _Combinator.descendant;
    if (position < source.length && _isCombinator(source[position])) {
      leading = _parseCombinator();
      _skipWhitespace();
    }
    final parts = <_Part>[];
    parts.add(_Part(leading, _parseCompound()));
    while (true) {
      final hadWhitespace = _skipWhitespace();
      if (position >= source.length) break;
      final char = source[position];
      if (char == ',' || char == ')') break;
      _Combinator combinator;
      if (_isCombinator(char)) {
        combinator = _parseCombinator();
        _skipWhitespace();
      } else if (hadWhitespace) {
        combinator = _Combinator.descendant;
      } else {
        throw FormatException('无效选择器: $source');
      }
      if (position >= source.length ||
          source[position] == ',' ||
          source[position] == ')') {
        throw FormatException('无效选择器: $source');
      }
      parts.add(_Part(combinator, _parseCompound()));
    }
    return _ComplexSelector(leading, parts);
  }

  _Compound _parseCompound() {
    final compound = _Compound();
    var consumed = false;
    while (position < source.length) {
      final char = source[position];
      if (_isWhitespace(char) ||
          char == ',' ||
          char == ')' ||
          _isCombinator(char)) {
        break;
      }
      if (char == '*') {
        position++;
        compound.simples.add(_SimpleSelector((_) => true));
        consumed = true;
      } else if (char == '#') {
        position++;
        final value = _readIdentifier();
        if (value.isEmpty) throw FormatException('无效选择器: $source');
        compound.simples.add(_SimpleSelector((el) => el.id == value));
        consumed = true;
      } else if (char == '.') {
        position++;
        final value = _readIdentifier();
        if (value.isEmpty) throw FormatException('无效选择器: $source');
        compound.simples
            .add(_SimpleSelector((el) => el.classes.contains(value)));
        consumed = true;
      } else if (char == '[') {
        compound.simples.add(_parseAttributeSelector());
        consumed = true;
      } else if (char == ':') {
        _pendingIndexFilters.clear();
        final pseudo = _parsePseudo();
        if (pseudo != null) compound.simples.add(pseudo);
        compound.indexFilters.addAll(_pendingIndexFilters);
        _pendingIndexFilters.clear();
        consumed = true;
      } else {
        final tag = _readIdentifier();
        if (tag.isEmpty) throw FormatException('无效选择器: $source');
        final lower = tag.toLowerCase();
        compound.simples.add(
          _SimpleSelector(
            (el) => (el.localName ?? '').toLowerCase() == lower,
          ),
        );
        consumed = true;
      }
    }
    if (!consumed) throw FormatException('无效选择器: $source');
    return compound;
  }

  _SimpleSelector? _parsePseudo() {
    position++; // :
    final nameStart = position;
    while (position < source.length &&
        RegExp(r'[A-Za-z0-9_-]').hasMatch(source[position])) {
      position++;
    }
    final name = source.substring(nameStart, position).toLowerCase();
    if (name.isEmpty) throw FormatException('无效伪类: $source');
    String? argument;
    if (position < source.length && source[position] == '(') {
      argument = _readBalanced();
    }
    final arg = argument?.trim();

    switch (name) {
      case 'first':
        return _indexPseudo(_IndexFilterKind.first);
      case 'last':
        return _indexPseudo(_IndexFilterKind.last);
      case 'eq':
        return _indexPseudo(
          _IndexFilterKind.eq,
          int.tryParse(arg ?? '') ?? 0,
        );
      case 'lt':
        return _indexPseudo(
          _IndexFilterKind.lt,
          int.tryParse(arg ?? '') ?? 0,
        );
      case 'gt':
        return _indexPseudo(
          _IndexFilterKind.gt,
          int.tryParse(arg ?? '') ?? 0,
        );
      case 'first-child':
        return _SimpleSelector((el) => _JsoupDom.childIndex(el) == 0);
      case 'last-child':
        return _SimpleSelector(
          (el) => _JsoupDom.childIndex(el) == _JsoupDom.siblingCount(el) - 1,
        );
      case 'only-child':
        return _SimpleSelector((el) => _JsoupDom.siblingCount(el) == 1);
      case 'first-of-type':
        return _SimpleSelector(
          (el) => _JsoupDom.typeIndex(el) == 0,
        );
      case 'last-of-type':
        return _SimpleSelector(
          (el) => _JsoupDom.typeIndex(el) == _JsoupDom.typeSiblingCount(el) - 1,
        );
      case 'only-of-type':
        return _SimpleSelector(
          (el) => _JsoupDom.typeSiblingCount(el) == 1,
        );
      case 'nth-child':
        final expression = _NthExpression.parse(arg ?? '');
        return _SimpleSelector(
          (el) => expression.matches(_JsoupDom.childIndex(el) + 1),
        );
      case 'nth-last-child':
        final expression = _NthExpression.parse(arg ?? '');
        return _SimpleSelector(
          (el) => expression.matches(
            _JsoupDom.siblingCount(el) - _JsoupDom.childIndex(el),
          ),
        );
      case 'nth-of-type':
        final expression = _NthExpression.parse(arg ?? '');
        return _SimpleSelector(
          (el) => expression.matches(_JsoupDom.typeIndex(el) + 1),
        );
      case 'nth-last-of-type':
        final expression = _NthExpression.parse(arg ?? '');
        return _SimpleSelector(
          (el) => expression.matches(
            _JsoupDom.typeSiblingCount(el) - _JsoupDom.typeIndex(el),
          ),
        );
      case 'empty':
        return _SimpleSelector(
          (el) => el.nodes.every((node) {
            if (node is dom.Element) return false;
            if (node is dom.Text) return node.data.isEmpty;
            return true;
          }),
        );
      case 'parent':
        return _SimpleSelector((el) => !_JsoupDom.isEmpty(el));
      case 'root':
        return _SimpleSelector(
          (el) => el.parent == null || el.parent is dom.Document,
        );
      case 'contains':
        final needle = _unquote(arg ?? '').toLowerCase();
        return _SimpleSelector(
          (el) => _JsoupDom.textOf(el).toLowerCase().contains(needle),
        );
      case 'containsown':
        final needle = _unquote(arg ?? '').toLowerCase();
        return _SimpleSelector(
          (el) => _JsoupDom.ownTextOf(el).toLowerCase().contains(needle),
        );
      case 'containswholetext':
        final needle = _unquote(arg ?? '').toLowerCase();
        return _SimpleSelector(
          (el) => _JsoupDom.wholeTextOf(el).toLowerCase().contains(needle),
        );
      case 'containswholeowntext':
        final needle = _unquote(arg ?? '').toLowerCase();
        return _SimpleSelector(
          (el) => _JsoupDom.wholeOwnTextOf(el).toLowerCase().contains(needle),
        );
      case 'containsdata':
        final needle = _unquote(arg ?? '').toLowerCase();
        return _SimpleSelector(
          (el) => _JsoupDom.dataOf(el).toLowerCase().contains(needle),
        );
      case 'matches':
        final regex = _JsoupDom.compileRegex(_unquote(arg ?? ''));
        return _SimpleSelector((el) {
          if (regex == null) return false;
          return regex.hasMatch(_JsoupDom.textOf(el));
        });
      case 'matchesown':
        final regex = _JsoupDom.compileRegex(_unquote(arg ?? ''));
        return _SimpleSelector((el) {
          if (regex == null) return false;
          return regex.hasMatch(_JsoupDom.ownTextOf(el));
        });
      case 'matcheswholetext':
        final regex = _JsoupDom.compileRegex(_unquote(arg ?? ''));
        return _SimpleSelector((el) {
          if (regex == null) return false;
          return regex.hasMatch(_JsoupDom.wholeTextOf(el));
        });
      case 'matcheswholeowntext':
        final regex = _JsoupDom.compileRegex(_unquote(arg ?? ''));
        return _SimpleSelector((el) {
          if (regex == null) return false;
          return regex.hasMatch(_JsoupDom.wholeOwnTextOf(el));
        });
      case 'not':
        final groups = _SelectorParser(arg ?? '').parse();
        return _SimpleSelector(
          (el) => !groups.any(
            (group) => LegadoJsoupSelector._matchesComplex(el, group, null),
          ),
        );
      case 'is':
      case 'where':
        final groups = _SelectorParser(arg ?? '').parse();
        return _SimpleSelector(
          (el) => groups.any(
            (group) => LegadoJsoupSelector._matchesComplex(el, group, null),
          ),
        );
      case 'has':
        final groups = _SelectorParser(arg ?? '').parse();
        return _SimpleSelector(
            (el) => LegadoJsoupSelector._matchesHas(el, groups));
      default:
        throw FormatException('不支持的伪类: :$name');
    }
  }

  String _readBalanced() {
    position++; // (
    final start = position;
    var depth = 1;
    var bracketDepth = 0;
    String? quote;
    var escaped = false;
    while (position < source.length) {
      final char = source[position];
      if (escaped) {
        escaped = false;
        position++;
        continue;
      }
      if (char == r'\') {
        escaped = true;
        position++;
        continue;
      }
      if (quote != null) {
        if (char == quote) quote = null;
        position++;
        continue;
      }
      if (char == '"' || char == "'") {
        quote = char;
        position++;
        continue;
      }
      if (char == '[') {
        bracketDepth++;
        position++;
        continue;
      }
      if (char == ']') {
        if (bracketDepth > 0) bracketDepth--;
        position++;
        continue;
      }
      if (char == '(') {
        if (bracketDepth == 0) depth++;
        position++;
        continue;
      }
      if (char == ')') {
        if (bracketDepth == 0) {
          depth--;
          if (depth == 0) {
            final content = source.substring(start, position);
            position++;
            return content;
          }
        }
        position++;
        continue;
      }
      position++;
    }
    throw FormatException('伪类括号未闭合: $source');
  }

  String _readIdentifier() {
    final start = position;
    while (position < source.length) {
      final char = source[position];
      if (_isWhitespace(char) ||
          char == '.' ||
          char == '#' ||
          char == ':' ||
          char == '[' ||
          char == ']' ||
          char == '(' ||
          char == ')' ||
          char == ',' ||
          _isCombinator(char)) {
        break;
      }
      position++;
    }
    return source.substring(start, position);
  }

  bool _skipWhitespace() {
    final start = position;
    while (position < source.length && _isWhitespace(source[position])) {
      position++;
    }
    return position > start;
  }

  static bool _isCombinator(String char) =>
      char == '>' || char == '+' || char == '~';
  static bool _isWhitespace(String char) =>
      char == ' ' || char == '\t' || char == '\n' || char == '\r';

  static String _unquote(String value) {
    final trimmed = value.trim();
    if (trimmed.length >= 2) {
      final first = trimmed[0];
      final last = trimmed[trimmed.length - 1];
      if ((first == '"' && last == '"') || (first == "'" && last == "'")) {
        return trimmed.substring(1, trimmed.length - 1);
      }
    }
    return trimmed;
  }
}

class _SimpleSelector {
  final bool Function(dom.Element element) predicate;

  _SimpleSelector(this.predicate);

  bool matches(dom.Element element) => predicate(element);
}
