import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ui_path.dart';

/// 禁止用 `color.withValues(alpha: ...)` 手造副标题灰/表面色，应使用 ColorScheme 角色。
class DesignNoAlphaColorRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_no_alpha_color',
    '不得使用 withValues(alpha: ...) 手调透明度造色，请改用 ColorScheme 语义角色（如 onSurfaceVariant / outline / surfaceContainerLow）。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignNoAlphaColorRule()
    : super(
        name: 'design_no_alpha_color',
        description:
            'Disallow withValues(alpha: ...) for semantic colors in UI code.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addMethodInvocation(this, _Visitor(this, context));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final DesignNoAlphaColorRule rule;

  final RuleContext context;
  _Visitor(this.rule, this.context);

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    if (node.methodName.name != 'withValues' || node.target == null) return;
    final hasAlpha = node.argumentList.arguments.any(
      (arg) => arg is NamedArgument && arg.name.lexeme == 'alpha',
    );
    if (hasAlpha) rule.reportAtNode(node);
  }
}
