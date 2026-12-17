import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ast_utils.dart';
import '../ui_path.dart';

/// 间距值必须落在 4dp 栅格标尺（0/2/4/8/12/16/20/24/32）上。
class DesignSpacingScaleOnlyRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_spacing_scale_only',
    '间距值 {0} 不在 4dp 栅格标尺（0/2/4/8/12/16/20/24/32）内，请使用间距 token。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignSpacingScaleOnlyRule()
    : super(
        name: 'design_spacing_scale_only',
        description: 'Restrict spacing literals to the 4dp grid scale.',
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
  static const _scale = {0, 2, 4, 8, 12, 16, 20, 24, 32};

  final DesignSpacingScaleOnlyRule rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    final name = createdTypeName(node);
    // 仅约束 EdgeInsets 内边距；SizedBox 尺寸常用于组件/占位尺寸，不在栅格约束内。
    if (!name.startsWith('EdgeInsets')) return;
    for (final arg in node.argumentList.arguments) {
      final Expression? expression;
      final String? argName;
      if (arg is NamedArgument) {
        expression = arg.argumentExpression;
        argName = arg.name.lexeme;
      } else if (arg is Expression) {
        expression = arg;
        argName = null;
      } else {
        continue;
      }
      final value = numericLiteralValue(expression);
      if (value == null) continue;
      if (!_scale.contains(value)) {
        rule.reportAtNode(
          expression,
          arguments: [argName == null ? '$value' : '$argName: $value'],
        );
      }
    }
  }
}
