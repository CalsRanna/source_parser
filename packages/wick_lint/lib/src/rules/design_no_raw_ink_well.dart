import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ui_path.dart';

/// 业务 UI 禁止直接使用裸 `InkWell` / `InkResponse`，应统一使用 `M3EInkWell`
/// 或设计系统组件，确保状态层、圆角与 E-Ink 降级一致。
class DesignNoRawInkWellRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_no_raw_ink_well',
    '禁止在业务 UI 直接使用 InkWell / InkResponse，请使用 M3EInkWell 或设计系统组件。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignNoRawInkWellRule()
    : super(
        name: 'design_no_raw_ink_well',
        description: 'Disallow raw InkWell/InkResponse in UI code.',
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
  final DesignNoRawInkWellRule rule;

  final RuleContext context;
  _Visitor(this.rule, this.context);

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    final name = node.constructorName.type.name.lexeme;
    if (name == 'InkWell' || name == 'InkResponse') {
      rule.reportAtNode(node);
    }
  }
}
