import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ast_utils.dart';
import '../ui_path.dart';

/// 禁止旧式 `BottomAppBar + endContained FAB` 工具栏，阅读器浮层用 M3EFloatingToolbar。
class DesignNoLegacyBottomBarRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_no_legacy_bottom_bar',
    '禁止使用旧式 {0}，阅读器工具栏请改用 M3EFloatingToolbar。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignNoLegacyBottomBarRule()
    : super(
        name: 'design_no_legacy_bottom_bar',
        description: 'Disallow legacy BottomAppBar + endContained FAB.',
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
    registry.addPrefixedIdentifier(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final DesignNoLegacyBottomBarRule rule;
  final RuleContext context;

  bool get _isManaged {
    final path = context.currentUnit?.file.path ?? '';
    return isDesignManagedPath(path);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (!_isManaged) return;
    if (createdTypeName(node) == 'BottomAppBar') {
      rule.reportAtNode(node, arguments: ['BottomAppBar']);
    }
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (!_isManaged) return;
    if (node.prefix.name == 'FloatingActionButtonLocation' &&
        node.identifier.name == 'endContained') {
      rule.reportAtNode(
        node,
        arguments: ['FloatingActionButtonLocation.endContained'],
      );
    }
  }
}
