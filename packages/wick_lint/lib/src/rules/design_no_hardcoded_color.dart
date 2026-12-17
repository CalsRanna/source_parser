import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ast_utils.dart';
import '../ui_path.dart';

/// 禁止硬编码 `Colors.*` / `Color(0x...)` 以及旧版 `withOpacity` / `withAlpha`，
/// 必须使用 ColorScheme 语义角色。
class DesignNoHardcodedColorRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_no_hardcoded_color',
    '禁止硬编码颜色 "{0}"，请使用 ColorScheme 语义角色（onSurface / onSurfaceVariant / outline / primary 等）。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignNoHardcodedColorRule()
    : super(
        name: 'design_no_hardcoded_color',
        description: 'Disallow hard-coded colors in UI code.',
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
    registry.addMethodInvocation(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final DesignNoHardcodedColorRule rule;
  final RuleContext context;

  bool get _isManaged {
    final path = context.currentUnit?.file.path ?? '';
    return isDesignManagedPath(path);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (!_isManaged) return;
    if (node.prefix.name != 'Colors') return;
    // 透明色不是语义色，允许。
    if (node.identifier.name == 'transparent') return;
    rule.reportAtNode(
      node,
      arguments: ['${node.prefix.name}.${node.identifier.name}'],
    );
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (!_isManaged) return;
    if (createdTypeName(node) == 'Color') {
      rule.reportAtNode(node, arguments: ['Color(...)']);
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (!_isManaged) return;
    final name = node.methodName.name;
    if (name == 'withOpacity' || name == 'withAlpha') {
      rule.reportAtNode(node, arguments: [name]);
    }
  }
}
