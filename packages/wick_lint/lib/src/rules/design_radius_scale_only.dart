import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ast_utils.dart';
import '../ui_path.dart';

/// 圆角值必须落在 8 级圆角标尺（0/4/8/12/16/20/28/9999）上。
class DesignRadiusScaleOnlyRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_radius_scale_only',
    '圆角值 {0} 不在 8 级圆角标尺（0/4/8/12/16/20/28/9999）内，请使用 design token。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignRadiusScaleOnlyRule()
    : super(
        name: 'design_radius_scale_only',
        description: 'Restrict BorderRadius/Radius to the design shape scale.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addMethodInvocation(this, _Visitor(this, context));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  static const _scale = {0, 4, 8, 12, 16, 20, 28, 9999};

  final DesignRadiusScaleOnlyRule rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    if (node.methodName.name != 'circular') return;
    final target = node.target;
    final targetName = target is SimpleIdentifier ? target.name : null;
    if (targetName != 'BorderRadius' && targetName != 'Radius') return;
    final args = node.argumentList.arguments;
    if (args.isEmpty) return;
    final first = args.first;
    if (first is! Expression) return;
    final value = numericLiteralValue(first);
    if (value == null) return;
    if (!_scale.contains(value)) {
      rule.reportAtNode(node, arguments: ['$value']);
    }
  }
}
