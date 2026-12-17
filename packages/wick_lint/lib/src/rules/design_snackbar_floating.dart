import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ast_utils.dart';
import '../ui_path.dart';

/// SnackBar 一律使用 `SnackBarBehavior.floating`。
class DesignSnackbarFloatingRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_snackbar_floating',
    'SnackBar 一律使用 SnackBarBehavior.floating，并配合 16dp 圆角与 inverseSurface 配色。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignSnackbarFloatingRule()
    : super(
        name: 'design_snackbar_floating',
        description: 'Require floating SnackBar behavior.',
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

  final DesignSnackbarFloatingRule rule;
  final RuleContext context;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    if (createdTypeName(node) != 'SnackBar') return;
    final behavior = namedArgumentValue(node.argumentList, 'behavior');
    if (!isPrefixedMember(behavior, 'SnackBarBehavior', 'floating')) {
      rule.reportAtNode(node);
    }
  }
}
