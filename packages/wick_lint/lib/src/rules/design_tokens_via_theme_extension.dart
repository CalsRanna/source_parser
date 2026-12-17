import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ui_path.dart';

/// 铁律 3：动效 Token 必须通过 ThemeExtension（`context.m3eMotion`）获取，
/// 业务 UI 不得继续引用旧的静态 `M3EMotion.*` 常量。
class DesignTokensViaThemeExtensionRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_tokens_via_theme_extension',
    '禁止在业务 UI 直接引用静态 M3EMotion.*，请改用 context.m3eMotion（ThemeExtension，可自动响应 E-Ink 与动效方案）。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignTokensViaThemeExtensionRule()
    : super(
        name: 'design_tokens_via_theme_extension',
        description: 'Require motion tokens via ThemeExtension in UI code.',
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
  final DesignTokensViaThemeExtensionRule rule;

  final RuleContext context;
  _Visitor(this.rule, this.context);

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    if (node.prefix.name == 'M3EMotion') {
      rule.reportAtNode(node);
    }
  }
}
