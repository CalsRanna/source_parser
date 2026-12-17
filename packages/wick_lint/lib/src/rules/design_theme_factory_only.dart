import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ast_utils.dart';

/// 铁律 3：统一由 `lib/design/foundation/app_theme_factory.dart` 构建 ThemeData，
/// 其他位置不得替换 ThemeData 或引入平行主题容器。
class DesignThemeFactoryOnlyRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_theme_factory_only',
    '禁止在 AppThemeFactory 之外直接构造 ThemeData，请通过 AppThemeFactory 统一组装设计 Token（ThemeExtension）。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignThemeFactoryOnlyRule()
    : super(
        name: 'design_theme_factory_only',
        description: 'Restrict ThemeData construction to the design factory.',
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

  final DesignThemeFactoryOnlyRule rule;
  final RuleContext context;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (createdTypeName(node) != 'ThemeData') return;
    final path = (context.currentUnit?.file.path ?? '').replaceAll('\\', '/');
    if (!path.contains('/lib/')) return;
    if (path.endsWith('/lib/design/foundation/app_theme_factory.dart')) return;
    rule.reportAtNode(node);
  }
}
