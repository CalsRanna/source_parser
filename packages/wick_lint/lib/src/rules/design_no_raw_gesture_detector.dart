import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ui_path.dart';

/// 列表项、卡片、操作块禁止套裸 `GestureDetector`，应使用带状态层的 InkWell / 原生按钮。
class DesignNoRawGestureDetectorRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_no_raw_gesture_detector',
    '禁止给可点击区域套裸 GestureDetector，请使用 InkWell / M3ESegmentedListTile 或原生按钮（提供状态层）。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignNoRawGestureDetectorRule()
    : super(
        name: 'design_no_raw_gesture_detector',
        description: 'Disallow raw GestureDetector in UI code.',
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

  final DesignNoRawGestureDetectorRule rule;
  final RuleContext context;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    final name = node.constructorName.type.name.lexeme;
    if (name == 'GestureDetector' || name == 'RawGestureDetector') {
      rule.reportAtNode(node);
    }
  }
}
