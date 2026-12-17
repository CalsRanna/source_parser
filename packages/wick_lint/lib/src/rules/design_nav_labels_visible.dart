import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ui_path.dart';

/// 顶层导航标签必须可见，禁止 `NavigationDestinationLabelBehavior.alwaysHide`。
class DesignNavLabelsVisibleRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_nav_labels_visible',
    '顶层导航标签必须可见，禁止 NavigationDestinationLabelBehavior.alwaysHide。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignNavLabelsVisibleRule()
    : super(
        name: 'design_nav_labels_visible',
        description: 'Disallow alwaysHide navigation labels.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addPrefixedIdentifier(this, _Visitor(this, context));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final DesignNavLabelsVisibleRule rule;

  final RuleContext context;
  _Visitor(this.rule, this.context);

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    if (node.prefix.name == 'NavigationDestinationLabelBehavior' &&
        node.identifier.name == 'alwaysHide') {
      rule.reportAtNode(node);
    }
  }
}
