import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ui_path.dart';

/// 禁止 `tapTargetSize: MaterialTapTargetSize.shrinkWrap`，热区必须 ≥ 48×48dp。
class DesignNoShrinkTapTargetRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_no_shrink_tap_target',
    '禁止压缩热区（MaterialTapTargetSize.shrinkWrap），可点击控件热区必须 ≥ 48×48dp。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignNoShrinkTapTargetRule()
    : super(
        name: 'design_no_shrink_tap_target',
        description: 'Disallow shrinkWrap tap target size in UI code.',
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

  final DesignNoShrinkTapTargetRule rule;
  final RuleContext context;

  bool get _isManaged {
    final path = context.currentUnit?.file.path ?? '';
    return isDesignManagedPath(path);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (!_isManaged) return;
    if (node.prefix.name == 'MaterialTapTargetSize' &&
        node.identifier.name == 'shrinkWrap') {
      rule.reportAtNode(node);
    }
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    if (!_isManaged) return;
    if (node.name.lexeme != 'tapTargetSize') return;
    final value = node.argumentExpression;
    final isShrink =
        (value is PrefixedIdentifier &&
            value.identifier.name == 'shrinkWrap') ||
        (value is SimpleIdentifier && value.name == 'shrinkWrap');
    if (isShrink) rule.reportAtNode(node);
  }
}
