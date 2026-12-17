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
    '禁止在业务 UI 写死 TextStyle(fontSize: ...)，请使用 Theme.of(context).textTheme 或 context.m3eText。',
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
    registry.addInstanceCreationExpression(this, _Visitor(this, context));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final DesignNoRawTextStyleRule rule;
  final RuleContext context;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    if (node.constructorName.type.name.lexeme != 'TextStyle') return;
    final hasFontSize = node.argumentList.arguments.any(
      (arg) => arg is NamedArgument && arg.name.lexeme == 'fontSize',
    );
    if (hasFontSize) rule.reportAtNode(node);
  }
}
