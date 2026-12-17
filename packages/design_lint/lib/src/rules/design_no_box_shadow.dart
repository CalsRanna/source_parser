import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ui_path.dart';

/// 禁止手写 `BoxShadow`，层级靠 surfaceContainerLow/High 明度阶梯表达。
class DesignNoBoxShadowRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_no_box_shadow',
    '禁止手写 BoxShadow，请使用 surfaceContainer* 明度阶梯表达层级。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignNoBoxShadowRule()
      : super(
          name: 'design_no_box_shadow',
          description: 'Disallow hand-written BoxShadow in UI code.',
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

  final DesignNoBoxShadowRule rule;
  final RuleContext context;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    if (node.constructorName.type.name.lexeme == 'BoxShadow') {
      rule.reportAtNode(node);
    }
  }
}
