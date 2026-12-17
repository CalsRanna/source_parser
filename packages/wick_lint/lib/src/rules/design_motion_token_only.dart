import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ast_utils.dart';
import '../ui_path.dart';

/// 禁止写死 `Curves.*` 与动画组件的固定 `Duration`，必须通过 `context.m3eMotion`
/// 弹簧 token 驱动，以自动响应 E-Ink 动效降级。
class DesignMotionTokenOnlyRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_motion_token_only',
    '禁止写死 {0}，请通过 context.m3eMotion 使用动效 token，确保自动响应 E-Ink 降级。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignMotionTokenOnlyRule()
    : super(
        name: 'design_motion_token_only',
        description:
            'Disallow hard-coded animation curves/durations in UI code.',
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
    registry.addInstanceCreationExpression(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final DesignMotionTokenOnlyRule rule;
  final RuleContext context;

  static const _singleAnimated = {
    'AnimationController',
    'TweenAnimationBuilder',
  };

  bool get _isManaged {
    final path = context.currentUnit?.file.path ?? '';
    return isDesignManagedPath(path);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (!_isManaged) return;
    if (node.prefix.name == 'Curves') {
      rule.reportAtNode(node, arguments: ['Curves.${node.identifier.name}']);
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (!_isManaged) return;
    final name = createdTypeName(node);
    if (!name.startsWith('Animated') && !_singleAnimated.contains(name)) {
      return;
    }
    final duration = namedArgumentValue(node.argumentList, 'duration');
    if (duration is InstanceCreationExpression &&
        createdTypeName(duration) == 'Duration') {
      rule.reportAtNode(node, arguments: ['$name 的固定 Duration']);
    }
  }
}
