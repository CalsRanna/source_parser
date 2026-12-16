import 'dart:math' as math;

import 'package:source_parser/legado/rule/js_runtime.dart';

/// 纯 Dart 的 JS 表达式求值器。
///
/// P1 阶段用于处理 `{{}}` 中常见的表达式（变量、算术、三元、字符串拼接、
/// 比较、`Math.*`、`parseInt`/`String` 等简单调用）。遇到语句、函数定义或
/// 不支持的语法时抛出 [LegadoJsUnsupportedException]，由后续阶段的完整 JS
/// 运行时接管。
class LegadoExpressionJsRuntime implements LegadoJsRuntime {
  const LegadoExpressionJsRuntime();

  @override
  Object? evaluate(String script, Map<String, Object?> bindings) {
    final parser = _ExpressionParser(_Lexer(script).tokenize(), bindings);
    final value = parser.parseExpression();
    if (!parser.isAtEnd) {
      throw LegadoJsUnsupportedException(
        '仅支持 JS 表达式，不支持语句: $script',
      );
    }
    return value;
  }
}

enum _TokenType { number, string, ident, op, eof }

class _Token {
  final _TokenType type;
  final String text;
  final Object? value;

  const _Token(this.type, this.text, [this.value]);
}

class _Lexer {
  _Lexer(this.source);

  final String source;
  int _pos = 0;

  List<_Token> tokenize() {
    final tokens = <_Token>[];
    while (true) {
      _skipWhitespace();
      if (_pos >= source.length) {
        tokens.add(const _Token(_TokenType.eof, ''));
        return tokens;
      }
      final c = source[_pos];
      if (_isDigit(c) ||
          (c == '.' &&
              _pos + 1 < source.length &&
              _isDigit(source[_pos + 1]))) {
        tokens.add(_readNumber());
      } else if (c == "'" || c == '"') {
        tokens.add(_readString());
      } else if (_isIdentStart(c)) {
        tokens.add(_readIdent());
      } else {
        tokens.add(_readOperator());
      }
    }
  }

  void _skipWhitespace() {
    while (_pos < source.length &&
        (source[_pos] == ' ' ||
            source[_pos] == '\t' ||
            source[_pos] == '\n' ||
            source[_pos] == '\r')) {
      _pos++;
    }
  }

  static bool _isDigit(String c) =>
      c.codeUnitAt(0) >= 0x30 && c.codeUnitAt(0) <= 0x39;

  static bool _isIdentStart(String c) {
    final u = c.codeUnitAt(0);
    return c == '_' ||
        c == r'$' ||
        (u >= 0x41 && u <= 0x5a) ||
        (u >= 0x61 && u <= 0x7a);
  }

  static bool _isIdentPart(String c) => _isDigit(c) || _isIdentStart(c);

  _Token _readNumber() {
    final start = _pos;
    while (_pos < source.length && _isDigit(source[_pos])) {
      _pos++;
    }
    if (_pos < source.length && source[_pos] == '.') {
      _pos++;
      while (_pos < source.length && _isDigit(source[_pos])) {
        _pos++;
      }
    }
    if (_pos < source.length && (source[_pos] == 'e' || source[_pos] == 'E')) {
      var look = _pos + 1;
      if (look < source.length &&
          (source[look] == '+' || source[look] == '-')) {
        look++;
      }
      if (look < source.length && _isDigit(source[look])) {
        _pos = look;
        while (_pos < source.length && _isDigit(source[_pos])) {
          _pos++;
        }
      }
    }
    final text = source.substring(start, _pos);
    final num? value =
        text.contains('.') || text.contains('e') || text.contains('E')
            ? double.tryParse(text)
            : int.tryParse(text) ?? double.tryParse(text);
    return _Token(_TokenType.number, text, value ?? double.nan);
  }

  _Token _readString() {
    final quote = source[_pos];
    _pos++;
    final buffer = StringBuffer();
    while (_pos < source.length) {
      final c = source[_pos];
      _pos++;
      if (c == quote) {
        return _Token(_TokenType.string, buffer.toString(), buffer.toString());
      }
      if (c == '\\' && _pos < source.length) {
        final esc = source[_pos];
        _pos++;
        if (esc == 'n') {
          buffer.write('\n');
        } else if (esc == 'r') {
          buffer.write('\r');
        } else if (esc == 't') {
          buffer.write('\t');
        } else if (esc == 'b') {
          buffer.write('\b');
        } else if (esc == 'f') {
          buffer.write('\f');
        } else if (esc == 'u') {
          if (_pos + 4 <= source.length) {
            final code = int.tryParse(
              source.substring(_pos, _pos + 4),
              radix: 16,
            );
            if (code != null) {
              buffer.writeCharCode(code);
              _pos += 4;
            } else {
              buffer.write('u');
            }
          } else {
            buffer.write('u');
          }
        } else {
          buffer.write(esc);
        }
      } else {
        buffer.write(c);
      }
    }
    throw LegadoJsUnsupportedException('字符串未闭合');
  }

  _Token _readIdent() {
    final start = _pos;
    while (_pos < source.length && _isIdentPart(source[_pos])) {
      _pos++;
    }
    final text = source.substring(start, _pos);
    return _Token(_TokenType.ident, text, text);
  }

  _Token _readOperator() {
    const multi = [
      '===',
      '!==',
      '==',
      '!=',
      '<=',
      '>=',
      '&&',
      '||',
      '??',
    ];
    for (final op in multi) {
      if (source.startsWith(op, _pos)) {
        _pos += op.length;
        return _Token(_TokenType.op, op);
      }
    }
    final c = source[_pos];
    _pos++;
    const singles = '+-*/%()?:!<>=.,[]';
    if (!singles.contains(c)) {
      throw LegadoJsUnsupportedException('不支持的字符: $c');
    }
    return _Token(_TokenType.op, c);
  }
}

class _ExpressionParser {
  _ExpressionParser(this.tokens, this.bindings);

  final List<_Token> tokens;
  final Map<String, Object?> bindings;
  int _index = 0;

  bool get isAtEnd => _peek.type == _TokenType.eof;

  _Token get _peek => tokens[_index];

  _Token _advance() => tokens[_index++];

  bool _checkOp(String op) => _peek.type == _TokenType.op && _peek.text == op;

  bool _matchOp(String op) {
    if (_checkOp(op)) {
      _index++;
      return true;
    }
    return false;
  }

  void _expectOp(String op) {
    if (!_matchOp(op)) {
      throw LegadoJsUnsupportedException('期望 "$op"，实际是 "${_peek.text}"');
    }
  }

  Object? parseExpression() => _parseConditional();

  Object? _parseConditional() {
    final condition = _parseLogicalOr();
    if (_matchOp('?')) {
      final whenTrue = _parseConditional();
      _expectOp(':');
      final whenFalse = _parseConditional();
      return _jsTruthy(condition) ? whenTrue : whenFalse;
    }
    return condition;
  }

  Object? _parseLogicalOr() {
    var left = _parseLogicalAnd();
    while (_matchOp('||')) {
      if (_jsTruthy(left)) {
        _parseLogicalAnd();
      } else {
        left = _parseLogicalAnd();
      }
    }
    return left;
  }

  Object? _parseLogicalAnd() {
    var left = _parseEquality();
    while (_matchOp('&&')) {
      if (!_jsTruthy(left)) {
        _parseEquality();
      } else {
        left = _parseEquality();
      }
    }
    return left;
  }

  Object? _parseEquality() {
    var left = _parseRelational();
    while (true) {
      if (_matchOp('===')) {
        left = _strictEquals(left, _parseRelational());
      } else if (_matchOp('!==')) {
        left = !_strictEquals(left, _parseRelational());
      } else if (_matchOp('==')) {
        left = _looseEquals(left, _parseRelational());
      } else if (_matchOp('!=')) {
        left = !_looseEquals(left, _parseRelational());
      } else {
        return left;
      }
    }
  }

  Object? _parseRelational() {
    var left = _parseAdditive();
    while (true) {
      if (_matchOp('<')) {
        left = _relational(left, _parseAdditive(), (c) => c < 0);
      } else if (_matchOp('<=')) {
        left = _relational(left, _parseAdditive(), (c) => c <= 0);
      } else if (_matchOp('>')) {
        left = _relational(left, _parseAdditive(), (c) => c > 0);
      } else if (_matchOp('>=')) {
        left = _relational(left, _parseAdditive(), (c) => c >= 0);
      } else {
        return left;
      }
    }
  }

  bool _relational(Object? a, Object? b, bool Function(num) test) {
    final result = _compare(a, b);
    if (result is double && result.isNaN) return false;
    return test(result);
  }

  Object? _parseAdditive() {
    var left = _parseMultiplicative();
    while (true) {
      if (_matchOp('+')) {
        final right = _parseMultiplicative();
        if (left is String || right is String) {
          left = _jsToString(left) + _jsToString(right);
        } else {
          left = _toNumber(left) + _toNumber(right);
        }
      } else if (_matchOp('-')) {
        left = _toNumber(left) - _toNumber(_parseMultiplicative());
      } else {
        return left;
      }
    }
  }

  Object? _parseMultiplicative() {
    var left = _parseUnary();
    while (true) {
      if (_matchOp('*')) {
        left = _toNumber(left) * _toNumber(_parseUnary());
      } else if (_matchOp('/')) {
        left = _toNumber(left) / _toNumber(_parseUnary());
      } else if (_matchOp('%')) {
        left = _remainder(_toNumber(left), _toNumber(_parseUnary()));
      } else {
        return left;
      }
    }
  }

  Object? _parseUnary() {
    if (_matchOp('!')) return !_jsTruthy(_parseUnary());
    if (_matchOp('-')) return -_toNumber(_parseUnary());
    if (_matchOp('+')) return _toNumber(_parseUnary());
    return _parsePostfix();
  }

  Object? _parsePostfix() {
    var value = _parsePrimary();
    while (true) {
      if (_matchOp('.')) {
        final name = _advance();
        if (name.type != _TokenType.ident) {
          throw LegadoJsUnsupportedException('"." 后应为属性名');
        }
        if (value is _BuiltinRef) {
          value = _getBuiltinMember(value.name, name.text);
          if (_checkOp('(')) {
            final args = _parseArguments();
            if (value is _BuiltinFunction) {
              value = _callBuiltin(value.name, args);
            } else {
              throw LegadoJsUnsupportedException('值不可调用');
            }
          }
        } else if (_checkOp('(')) {
          final args = _parseArguments();
          if (value is _BuiltinFunction) {
            value = _callBuiltin(value.name, args);
          } else {
            value = _callMethod(value, name.text, args);
          }
        } else if (value is _BuiltinFunction) {
          throw LegadoJsUnsupportedException('不支持的属性访问: .$name');
        } else {
          value = _getProperty(value, name.text);
        }
      } else if (_matchOp('[')) {
        final index = parseExpression();
        _expectOp(']');
        value = _getIndex(value, index);
      } else if (_checkOp('(')) {
        final args = _parseArguments();
        if (value is _BuiltinFunction) {
          value = _callBuiltin(value.name, args);
        } else if (value is _BuiltinRef) {
          throw LegadoJsUnsupportedException('${value.name} 不是函数');
        } else {
          throw LegadoJsUnsupportedException('值不可调用');
        }
      } else {
        return value;
      }
    }
  }

  List<Object?> _parseArguments() {
    _expectOp('(');
    final args = <Object?>[];
    if (!_matchOp(')')) {
      do {
        args.add(parseExpression());
      } while (_matchOp(','));
      _expectOp(')');
    }
    return args;
  }

  Object? _parsePrimary() {
    final token = _advance();
    switch (token.type) {
      case _TokenType.number:
      case _TokenType.string:
        return token.value;
      case _TokenType.ident:
        return _resolveIdentifier(token.text);
      case _TokenType.op:
        if (token.text == '(') {
          final value = parseExpression();
          _expectOp(')');
          return value;
        }
        if (token.text == '[') {
          final list = <Object?>[];
          if (!_matchOp(']')) {
            do {
              list.add(parseExpression());
            } while (_matchOp(','));
            _expectOp(']');
          }
          return list;
        }
        throw LegadoJsUnsupportedException('意外的符号: ${token.text}');
      case _TokenType.eof:
        throw LegadoJsUnsupportedException('表达式不完整');
    }
  }

  Object? _resolveIdentifier(String name) {
    switch (name) {
      case 'true':
        return true;
      case 'false':
        return false;
      case 'null':
      case 'undefined':
        return null;
      case 'NaN':
        return double.nan;
      case 'Infinity':
        return double.infinity;
      case 'Math':
        return const _BuiltinRef('Math');
      case 'String':
      case 'Number':
      case 'Boolean':
      case 'parseInt':
      case 'parseFloat':
      case 'isNaN':
        return _BuiltinFunction(name);
    }
    const statementKeywords = {
      'var',
      'let',
      'const',
      'function',
      'return',
      'if',
      'else',
      'for',
      'while',
      'switch',
      'try',
      'new',
    };
    if (statementKeywords.contains(name)) {
      throw LegadoJsUnsupportedException('暂不支持 JS 语句关键字: $name');
    }
    if (bindings.containsKey(name)) {
      return bindings[name];
    }
    throw LegadoJsException('未定义的变量: $name');
  }
}

class _BuiltinRef {
  final String name;
  const _BuiltinRef(this.name);
}

class _BuiltinFunction {
  final String name;
  const _BuiltinFunction(this.name);
}

String _repeat(String value, int count) => List.filled(count, value).join();

Object? _getBuiltinMember(String object, String member) {
  if (object == 'Math') {
    switch (member) {
      case 'PI':
        return math.pi;
      case 'E':
        return math.e;
      case 'LN2':
        return math.ln2;
      case 'LN10':
        return math.ln10;
      case 'SQRT2':
        return math.sqrt2;
    }
  }
  return _BuiltinFunction('$object.$member');
}

Object? _callBuiltin(String name, List<Object?> args) {
  Object? arg(int i) => i < args.length ? args[i] : null;
  switch (name) {
    case 'parseInt':
      final text = _jsToString(arg(0)).trim();
      final radix =
          arg(1) == null ? 10 : _toNumber(arg(1)).toInt().clamp(2, 36);
      var index = 0;
      if (index < text.length && (text[index] == '+' || text[index] == '-')) {
        index++;
      }
      var end = index;
      while (
          end < text.length && int.tryParse(text[end], radix: radix) != null) {
        end++;
      }
      if (end == index) return double.nan;
      return int.tryParse(text.substring(0, end), radix: radix) ?? double.nan;
    case 'parseFloat':
      final text = _jsToString(arg(0)).trim();
      final match =
          RegExp(r'^[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?').firstMatch(text);
      if (match == null) return double.nan;
      return double.tryParse(match.group(0)!) ?? double.nan;
    case 'String':
      return _jsToString(arg(0));
    case 'Number':
      return _toNumber(arg(0));
    case 'Boolean':
      return _jsTruthy(arg(0));
    case 'isNaN':
      final n = _toNumber(arg(0));
      return n is double && n.isNaN;
    case 'Math.floor':
      return _toNumber(arg(0)).floor();
    case 'Math.ceil':
      return _toNumber(arg(0)).ceil();
    case 'Math.round':
      return _toNumber(arg(0)).round();
    case 'Math.trunc':
      return _toNumber(arg(0)).truncate();
    case 'Math.abs':
      return _toNumber(arg(0)).abs();
    case 'Math.max':
      var max = double.negativeInfinity;
      for (final a in args) {
        final n = _toNumber(a).toDouble();
        if (n.isNaN) return double.nan;
        if (n > max) max = n;
      }
      return args.isEmpty ? double.negativeInfinity : _normalizeNum(max);
    case 'Math.min':
      var min = double.infinity;
      for (final a in args) {
        final n = _toNumber(a).toDouble();
        if (n.isNaN) return double.nan;
        if (n < min) min = n;
      }
      return args.isEmpty ? double.infinity : _normalizeNum(min);
    case 'Math.pow':
      return math.pow(_toNumber(arg(0)), _toNumber(arg(1)));
    case 'Math.sqrt':
      return math.sqrt(_toNumber(arg(0)).toDouble());
    case 'Math.sign':
      final n = _toNumber(arg(0));
      return n > 0 ? 1 : (n < 0 ? -1 : n);
    case 'Math.log':
      return math.log(_toNumber(arg(0)).toDouble());
    case 'Math.random':
      return math.Random().nextDouble();
  }
  throw LegadoJsUnsupportedException('不支持的函数: $name');
}

num _normalizeNum(num value) {
  if (value is double && value.isFinite && value == value.truncateToDouble()) {
    return value.toInt();
  }
  return value;
}

Object? _callMethod(Object? receiver, String name, List<Object?> args) {
  Object? arg(int i) => i < args.length ? args[i] : null;
  if (receiver is String) {
    switch (name) {
      case 'trim':
        return receiver.trim();
      case 'trimStart':
        return receiver.trimLeft();
      case 'trimEnd':
        return receiver.trimRight();
      case 'toLowerCase':
        return receiver.toLowerCase();
      case 'toUpperCase':
        return receiver.toUpperCase();
      case 'charAt':
        final i = _toNumber(arg(0)).toInt();
        return i >= 0 && i < receiver.length ? receiver[i] : '';
      case 'charCodeAt':
        final i = _toNumber(arg(0)).toInt();
        return i >= 0 && i < receiver.length
            ? receiver.codeUnitAt(i)
            : double.nan;
      case 'indexOf':
        return receiver.indexOf(_jsToString(arg(0)));
      case 'lastIndexOf':
        return receiver.lastIndexOf(_jsToString(arg(0)));
      case 'includes':
        return receiver.contains(_jsToString(arg(0)));
      case 'startsWith':
        return receiver.startsWith(_jsToString(arg(0)));
      case 'endsWith':
        return receiver.endsWith(_jsToString(arg(0)));
      case 'substring':
      case 'slice':
        var start = arg(0) == null ? 0 : _toNumber(arg(0)).toInt();
        if (start < 0 && name == 'slice') start += receiver.length;
        start = start.clamp(0, receiver.length);
        if (arg(1) == null) return receiver.substring(start);
        var end = _toNumber(arg(1)).toInt();
        if (end < 0 && name == 'slice') end += receiver.length;
        end = end.clamp(0, receiver.length);
        if (end < start) return '';
        return receiver.substring(start, end);
      case 'substr':
        var start = arg(0) == null ? 0 : _toNumber(arg(0)).toInt();
        if (start < 0) start = math.max(0, receiver.length + start);
        if (start >= receiver.length) return '';
        final available = receiver.length - start;
        final length = arg(1) == null
            ? available
            : _toNumber(arg(1)).toInt().clamp(0, available);
        return receiver.substring(start, start + length);
      case 'replace':
      case 'replaceAll':
        final from = _jsToString(arg(0));
        final to = _jsToString(arg(1));
        return name == 'replace'
            ? receiver.replaceFirst(from, to)
            : receiver.replaceAll(from, to);
      case 'split':
        return receiver.split(_jsToString(arg(0)));
      case 'padStart':
        final width = _toNumber(arg(0)).toInt();
        final pad = arg(1) == null ? ' ' : _jsToString(arg(1));
        if (receiver.length >= width || pad.isEmpty) return receiver;
        final needed = width - receiver.length;
        return _repeat(pad, (needed / pad.length).ceil()).substring(0, needed) +
            receiver;
      case 'padEnd':
        final width = _toNumber(arg(0)).toInt();
        final pad = arg(1) == null ? ' ' : _jsToString(arg(1));
        if (receiver.length >= width || pad.isEmpty) return receiver;
        final needed = width - receiver.length;
        return receiver +
            _repeat(pad, (needed / pad.length).ceil()).substring(0, needed);
    }
  } else if (receiver is num) {
    switch (name) {
      case 'toFixed':
        final digits = arg(0) == null ? 0 : _toNumber(arg(0)).toInt();
        return receiver.toStringAsFixed(digits.clamp(0, 20));
      case 'toString':
        return _jsToString(receiver);
    }
  } else if (receiver is List) {
    switch (name) {
      case 'join':
        final sep = arg(0) == null ? ',' : _jsToString(arg(0));
        return receiver.map(_jsToString).join(sep);
      case 'slice':
        var start = arg(0) == null ? 0 : _toNumber(arg(0)).toInt();
        if (start < 0) start += receiver.length;
        start = start.clamp(0, receiver.length);
        if (arg(1) == null) return receiver.sublist(start);
        var end = _toNumber(arg(1)).toInt();
        if (end < 0) end += receiver.length;
        end = end.clamp(0, receiver.length);
        if (end < start) return <Object?>[];
        return receiver.sublist(start, end);
      case 'indexOf':
        return receiver.indexOf(arg(0));
    }
  }
  throw LegadoJsUnsupportedException('不支持的方法: $name');
}

Object? _getProperty(Object? value, String name) {
  if (value == null) {
    throw LegadoJsException('无法读取 null 的属性: $name');
  }
  if (value is Map) {
    if (value.containsKey(name)) return value[name];
    return null;
  }
  if (value is String) {
    if (name == 'length') return value.length;
  }
  if (value is List) {
    if (name == 'length') return value.length;
  }
  throw LegadoJsUnsupportedException('不支持的属性访问: .$name');
}

Object? _getIndex(Object? value, Object? index) {
  if (value is List) {
    final i = _toNumber(index).toInt();
    if (i < 0 || i >= value.length) return null;
    return value[i];
  }
  if (value is String) {
    final i = _toNumber(index).toInt();
    if (i < 0 || i >= value.length) return null;
    return value[i];
  }
  if (value is Map) {
    return value[index] ?? value[_jsToString(index)];
  }
  if (value == null) {
    throw LegadoJsException('无法索引 null');
  }
  return null;
}

bool _jsTruthy(Object? value) {
  if (value == null) return false;
  if (value is bool) return value;
  if (value is num) {
    if (value.isNaN) return false;
    return value != 0;
  }
  if (value is String) return value.isNotEmpty;
  return true;
}

String _jsToString(Object? value) {
  if (value == null) return 'null';
  if (value is String) return value;
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is double) {
    if (value.isNaN) return 'NaN';
    if (value.isInfinite) return value > 0 ? 'Infinity' : '-Infinity';
    if (value == value.truncateToDouble() && value.abs() < 1e21) {
      return value.toInt().toString();
    }
    return value.toString();
  }
  if (value is List) return value.map(_jsToString).join(',');
  return value.toString();
}

num _toNumber(Object? value) {
  if (value == null) return 0;
  if (value is num) return value;
  if (value is bool) return value ? 1 : 0;
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return 0;
    return num.tryParse(trimmed) ?? double.nan;
  }
  return double.nan;
}

num _remainder(num a, num b) {
  if (a is int && b is int) return a.remainder(b);
  final x = a.toDouble();
  final y = b.toDouble();
  if (y == 0 || x.isNaN || y.isNaN || x.isInfinite) return double.nan;
  return x - y * (x / y).truncateToDouble();
}

bool _strictEquals(Object? a, Object? b) {
  if (a == null || b == null) return a == null && b == null;
  if (a is num && b is num) {
    if (a.isNaN || b.isNaN) return false;
    return a == b;
  }
  if (a is String && b is String) return a == b;
  if (a is bool && b is bool) return a == b;
  return identical(a, b);
}

bool _looseEquals(Object? a, Object? b) {
  if (a == null || b == null) return a == null && b == null;
  if (a is num && b is num) {
    if (a.isNaN || b.isNaN) return false;
    return a == b;
  }
  if (a is bool || b is bool) {
    final na = a is bool ? (a ? 1 : 0) : (a is num ? a : double.nan);
    final nb = b is bool ? (b ? 1 : 0) : (b is num ? b : double.nan);
    if (a is num || b is num || (a is bool && b is bool)) return na == nb;
    if (a is String || b is String) {
      return _toNumber(a) == _toNumber(b);
    }
    return false;
  }
  if (a is String && b is String) return a == b;
  if (a is num || b is num) {
    final na = _toNumber(a);
    final nb = _toNumber(b);
    if (na is double && na.isNaN) return false;
    if (nb is double && nb.isNaN) return false;
    return na == nb;
  }
  return identical(a, b);
}

num _compare(Object? a, Object? b) {
  if (a is String && b is String) return a.compareTo(b).toDouble();
  final na = _toNumber(a).toDouble();
  final nb = _toNumber(b).toDouble();
  if (na.isNaN || nb.isNaN) return double.nan;
  return na.compareTo(nb);
}
