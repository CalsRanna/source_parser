import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ui_path.dart';

/// 禁止使用 `surfaceTint` 叠色，表面层级用 surfaceContainer* 纯色阶梯。
class DesignNoSurfaceTintRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_no_surface_tint',
    '禁止使用 surfaceTint 叠色，请使用 colorScheme.surfaceContainerLow / High。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignNoSurfaceTintRule()
      : super(
          name: 'design_no_surface_tint',
          description: 'Disallow surfaceTint in UI code.',
        );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final visitor = _Visitor(this, context);
    registry.addPrefixedIdentifier(this, visitor);
    registry.addNamedArgument(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final DesignNoSurfaceTintRule rule;
  final RuleContext context;

  bool get _isManaged {
    final path = context.currentUnit?.file.path ?? '';
    return isDesignManagedPath(path);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (!_isManaged) return;
    if (node.identifier.name == 'surfaceTint') rule.reportAtNode(node);
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    if (!_isManaged) return;
    if (node.name.lexeme == 'surfaceTint') rule.reportAtNode(node);
  }
}
