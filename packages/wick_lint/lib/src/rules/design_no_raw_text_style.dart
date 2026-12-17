import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ui_path.dart';

/// 禁止在业务 UI 写死 `TextStyle(fontSize: ...)`，应使用 textTheme / m3eText。
class DesignNoRawTextStyleRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_no_raw_text_style',
    '禁止在业务 UI 写死 TextStyle，请使用 Theme.of(context).textTheme 或 context.m3eText。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignNoRawTextStyleRule()
    : super(
        name: 'design_no_raw_text_style',
        description: 'Disallow hard-coded TextStyle(fontSize: ...) in UI code.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final visitor = _Visitor(this, context);
    registry.addInstanceCreationExpression(this, visitor);
    registry.addMethodInvocation(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  static const _visualArgs = {
    'fontSize',
    'height',
    'fontFamily',
    'fontFamilyFallback',
    'fontWeight',
    'fontStyle',
    'color',
    'letterSpacing',
    'wordSpacing',
    'decoration',
    'backgroundColor',
    'shadows',
  };

  // 允许基于 textTheme 做 copyWith(color/fontWeight 等) 强调调整，
  // 仅拦截手写 fontSize 这类脱离排版标尺的写法。
  static const _copyWithArgs = {'fontSize'};
  final DesignNoRawTextStyleRule rule;

  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    if (node.constructorName.type.name.lexeme != 'TextStyle') return;
    final hasVisualArg = node.argumentList.arguments.any(
      (arg) => arg is NamedArgument && _visualArgs.contains(arg.name.lexeme),
    );
    if (hasVisualArg) rule.reportAtNode(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    if (node.methodName.name != 'copyWith') return;
    final hasVisualArg = node.argumentList.arguments.any(
      (arg) => arg is NamedArgument && _copyWithArgs.contains(arg.name.lexeme),
    );
    if (hasVisualArg) rule.reportAtNode(node);
  }
}
