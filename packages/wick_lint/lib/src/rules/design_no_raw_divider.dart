import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ui_path.dart';

/// 分组列表禁用 `Divider()`，改用 M3ESegmentedListSection（2dp 间隙 + 圆角）。
class DesignNoRawDividerRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_no_raw_divider',
    '禁止使用裸 Divider/VerticalDivider 堆叠列表项，请改用 M3ESegmentedListSection。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignNoRawDividerRule()
      : super(
          name: 'design_no_raw_divider',
          description: 'Disallow raw Divider in UI code.',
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

  final DesignNoRawDividerRule rule;
  final RuleContext context;

  static const _names = {'Divider', 'VerticalDivider'};

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    if (_names.contains(node.constructorName.type.name.lexeme)) {
      rule.reportAtNode(node);
    }
  }
}
