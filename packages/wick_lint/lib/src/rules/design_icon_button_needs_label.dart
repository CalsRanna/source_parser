import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ast_utils.dart';
import '../ui_path.dart';

/// 纯图标按钮必须提供 `tooltip` 或外层 `Semantics(label: ...)`。
class DesignIconButtonNeedsLabelRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_icon_button_needs_label',
    '纯图标按钮必须提供 tooltip 或外层 Semantics(label: ...)，确保语义可读。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignIconButtonNeedsLabelRule()
    : super(
        name: 'design_icon_button_needs_label',
        description: 'Require label on icon-only buttons.',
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
  final DesignIconButtonNeedsLabelRule rule;

  final RuleContext context;
  _Visitor(this.rule, this.context);

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    if (createdTypeName(node) != 'IconButton') return;
    if (namedArgumentValue(node.argumentList, 'tooltip') != null) return;
    if (_hasSemanticsAncestor(node)) return;
    rule.reportAtNode(node);
  }

  bool _hasSemanticsAncestor(AstNode node) {
    for (
      AstNode? parent = node.parent;
      parent != null &&
          parent is! FunctionDeclaration &&
          parent is! MethodDeclaration;
      parent = parent.parent
    ) {
      if (parent is InstanceCreationExpression &&
          createdTypeName(parent) == 'Semantics' &&
          namedArgumentValue(parent.argumentList, 'label') != null) {
        return true;
      }
    }
    return false;
  }
}
