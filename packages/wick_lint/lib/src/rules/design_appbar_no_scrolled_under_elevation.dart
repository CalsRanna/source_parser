import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ast_utils.dart';
import '../ui_path.dart';

/// 二级页面 AppBar 必须 `scrolledUnderElevation: 0`，滚动后以 surfaceContainer 过渡。
class DesignAppBarNoScrolledUnderElevationRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_appbar_no_scrolled_under_elevation',
    'AppBar 必须设置 scrolledUnderElevation: 0，滚动后底色过渡至 surfaceContainer 而非阴影。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignAppBarNoScrolledUnderElevationRule()
    : super(
        name: 'design_appbar_no_scrolled_under_elevation',
        description: 'Require scrolledUnderElevation: 0 on AppBar.',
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

  final DesignAppBarNoScrolledUnderElevationRule rule;
  final RuleContext context;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    if (createdTypeName(node) != 'AppBar') return;
    final value = namedArgumentValue(
      node.argumentList,
      'scrolledUnderElevation',
    );
    final numeric = numericLiteralValue(value);
    if (value == null || (numeric != null && numeric != 0)) {
      rule.reportAtNode(node);
    }
  }
}
