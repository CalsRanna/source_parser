import 'package:analyzer/dart/ast/ast.dart';

/// 取命名参数的值表达式。
Expression? namedArgumentValue(ArgumentList arguments, String name) {
  for (final arg in arguments.arguments) {
    if (arg is NamedArgument && arg.name.lexeme == name) {
      return arg.argumentExpression;
    }
  }
  return null;
}

/// 取实例创建表达式的类型名（如 `const BoxShadow()` -> `BoxShadow`）。
String createdTypeName(InstanceCreationExpression node) =>
    node.constructorName.type.name.lexeme;

/// 解析数字字面量（支持负数前缀），非字面量返回 null。
num? numericLiteralValue(Expression? expression) {
  if (expression == null) return null;
  if (expression is IntegerLiteral) return expression.value;
  if (expression is DoubleLiteral) return expression.value;
  if (expression is PrefixExpression &&
      expression.operator.lexeme == '-' &&
      (expression.operand is IntegerLiteral ||
          expression.operand is DoubleLiteral)) {
    final operand = expression.operand;
    final value = operand is IntegerLiteral
        ? operand.value
        : (operand as DoubleLiteral).value;
    return value == null ? null : -value;
  }
  return null;
}

/// 判断表达式是否为 `Prefix.member` 形式。
bool isPrefixedMember(Expression? expression, String prefix, String member) {
  return expression is PrefixedIdentifier &&
      expression.prefix.name == prefix &&
      expression.identifier.name == member;
}
