/// Legado `RuleAnalyzer` 的 Dart 移植。
///
/// 用于在包含选择器（`[ ]`、`( )`）、引号和嵌套结构的规则字符串中安全地按
/// `&&`、`||`、`%%`、`@` 等分隔符切分规则，避免误切 JSONPath / 正则 / JS 中的
/// 同名符号；同时负责替换 `{$.rule}` 形式的内嵌规则。
class RuleAnalyzer {
  final String queue;

  /// 为 true 时使用代码平衡组（JSONPath / JS），否则使用规则平衡组。
  final bool code;

  int _pos = 0;

  int _start = 0;
  int _startX = 0;
  final List<String> _rule = [];
  int _step = 0;

  /// 当前分割字符串（`&&` / `||` / `%%` 等）。
  String elementsType = '';

  RuleAnalyzer(this.queue, {this.code = false});

  List<String> get rule => _rule;

  /// 替换形如 `{$...}` 的内嵌规则。
  String innerRule(
    String inner, {
    int startStep = 1,
    int endStep = 1,
    required String? Function(String) fr,
  }) {
    final st = StringBuffer();

    while (_consumeTo(inner)) {
      final posPre = _pos;
      if (_chompBalanced('{', '}')) {
        final frv = fr(queue.substring(posPre + startStep, _pos - endStep));
        if (frv != null && frv.isNotEmpty) {
          st.write(queue.substring(_startX, posPre));
          st.write(frv);
          _startX = _pos;
          continue;
        }
      }
      _pos += inner.length;
    }

    if (_startX == 0) return '';
    st.write(queue.substring(_startX));
    return st.toString();
  }

  /// 按起止字符串替换内嵌规则（如 URL 中的 `{{...}}`）。
  String innerRuleBetween(
    String startStr,
    String endStr,
    String? Function(String) fr,
  ) {
    final st = StringBuffer();
    while (_consumeTo(startStr)) {
      _pos += startStr.length;
      final posPre = _pos;
      if (_consumeTo(endStr)) {
        final frv = fr(queue.substring(posPre, _pos));
        st.write(queue.substring(_startX, posPre - startStr.length));
        st.write(frv ?? '');
        _pos += endStr.length;
        _startX = _pos;
      }
    }
    if (_startX == 0) return queue;
    st.write(queue.substring(_startX));
    return st.toString();
  }

  /// 将位置重置为 0，方便复用。
  void reSetPos() {
    _pos = 0;
    _startX = 0;
  }

  /// 按给定分隔符列表切分规则。
  ///
  /// 与 Legado 一致：实际使用的分隔符类型由最先出现的那个决定，后续只按该
  /// 类型切分，结果写入 [elementsType]。
  List<String> splitRule(List<String> split) {
    if (split.length == 1) {
      elementsType = split[0];
      if (!_consumeTo(elementsType)) {
        _rule.add(queue.substring(_startX));
        return _rule;
      }
      _step = elementsType.length;
      return _splitRuleNext();
    } else if (!_consumeToAny(split)) {
      _rule.add(queue.substring(_startX));
      return _rule;
    }

    final end = _pos;
    _pos = _start;

    do {
      final st = _findToAny(const ['[', '(']);

      if (st == -1) {
        _rule
          ..clear()
          ..add(queue.substring(_startX, end));
        elementsType = queue.substring(end, end + _step);
        _pos = end + _step;
        while (_consumeTo(elementsType)) {
          _rule.add(queue.substring(_start, _pos));
          _pos += _step;
        }
        _rule.add(queue.substring(_pos));
        return _rule;
      }

      if (st > end) {
        _rule
          ..clear()
          ..add(queue.substring(_startX, end));
        elementsType = queue.substring(end, end + _step);
        _pos = end + _step;
        while (_consumeTo(elementsType) && _pos < st) {
          _rule.add(queue.substring(_start, _pos));
          _pos += _step;
        }
        if (_pos > st) {
          _startX = _start;
          return _splitRuleNext();
        } else {
          _rule.add(queue.substring(_pos));
          return _rule;
        }
      }

      _pos = st;
      final next = queue[_pos] == '[' ? ']' : ')';
      if (!_chompBalanced(queue[_pos], next)) {
        throw FormatException('${queue.substring(0, _start)}后未平衡');
      }
    } while (end > _pos);

    _start = _pos;
    return splitRule(split);
  }

  /// 修剪当前规则之前的 `@` 或者空白符。
  void trim() {
    if (_pos >= queue.length) return;
    final first = queue.codeUnitAt(_pos);
    if (first == 0x40 || first < 0x21) {
      _pos++;
      while (_pos < queue.length) {
        final unit = queue.codeUnitAt(_pos);
        if (unit != 0x40 && unit >= 0x21) break;
        _pos++;
      }
      _start = _pos;
      _startX = _pos;
    }
  }

  bool _chompBalanced(String open, String close) {
    return code
        ? _chompCodeBalanced(open, close)
        : _chompRuleBalanced(open, close);
  }

  bool _chompCodeBalanced(String open, String close) {
    var pos = _pos;
    var depth = 0;
    var otherDepth = 0;
    var inSingleQuote = false;
    var inDoubleQuote = false;

    do {
      if (pos == queue.length) break;
      final c = queue[pos];
      pos++;
      if (c != '\\') {
        if (c == "'" && !inDoubleQuote) {
          inSingleQuote = !inSingleQuote;
        } else if (c == '"' && !inSingleQuote) {
          inDoubleQuote = !inDoubleQuote;
        }
        if (inSingleQuote || inDoubleQuote) continue;

        if (c == '[') {
          depth++;
        } else if (c == ']') {
          depth--;
        } else if (depth == 0) {
          if (c == open) {
            otherDepth++;
          } else if (c == close) {
            otherDepth--;
          }
        }
      } else {
        pos++;
      }
    } while (depth > 0 || otherDepth > 0);

    if (depth > 0 || otherDepth > 0) return false;
    _pos = pos;
    return true;
  }

  bool _chompRuleBalanced(String open, String close) {
    var pos = _pos;
    var depth = 0;
    var inSingleQuote = false;
    var inDoubleQuote = false;

    do {
      if (pos == queue.length) break;
      final c = queue[pos];
      pos++;
      if (c == "'" && !inDoubleQuote) {
        inSingleQuote = !inSingleQuote;
      } else if (c == '"' && !inSingleQuote) {
        inDoubleQuote = !inDoubleQuote;
      }

      if (inSingleQuote || inDoubleQuote) continue;
      if (c == '\\') {
        pos++;
        continue;
      }

      if (c == open) {
        depth++;
      } else if (c == close) {
        depth--;
      }
    } while (depth > 0);

    if (depth > 0) return false;
    _pos = pos;
    return true;
  }

  bool _consumeTo(String seq) {
    _start = _pos;
    final offset = queue.indexOf(seq, _pos);
    if (offset != -1) {
      _pos = offset;
      return true;
    }
    return false;
  }

  bool _consumeToAny(List<String> seq) {
    var pos = _pos;
    while (pos != queue.length) {
      for (final s in seq) {
        if (queue.startsWith(s, pos)) {
          _step = s.length;
          _pos = pos;
          return true;
        }
      }
      pos++;
    }
    return false;
  }

  int _findToAny(List<String> seq) {
    var pos = _pos;
    while (pos != queue.length) {
      final c = queue[pos];
      for (final s in seq) {
        if (c == s) return pos;
      }
      pos++;
    }
    return -1;
  }

  List<String> _splitRuleNext() {
    final end = _pos;
    _pos = _start;

    do {
      final st = _findToAny(const ['[', '(']);

      if (st == -1) {
        _rule.add(queue.substring(_startX, end));
        _pos = end + _step;
        while (_consumeTo(elementsType)) {
          _rule.add(queue.substring(_start, _pos));
          _pos += _step;
        }
        _rule.add(queue.substring(_pos));
        return _rule;
      }

      if (st > end) {
        _rule.add(queue.substring(_startX, end));
        _pos = end + _step;
        while (_consumeTo(elementsType) && _pos < st) {
          _rule.add(queue.substring(_start, _pos));
          _pos += _step;
        }
        if (_pos > st) {
          _startX = _start;
          return _splitRuleNext();
        } else {
          _rule.add(queue.substring(_pos));
          return _rule;
        }
      }

      _pos = st;
      final next = queue[_pos] == '[' ? ']' : ')';
      if (!_chompBalanced(queue[_pos], next)) {
        throw FormatException('${queue.substring(0, _start)}后未平衡');
      }
    } while (end > _pos);

    _start = _pos;
    if (!_consumeTo(elementsType)) {
      _rule.add(queue.substring(_startX));
      return _rule;
    }
    return _splitRuleNext();
  }
}
