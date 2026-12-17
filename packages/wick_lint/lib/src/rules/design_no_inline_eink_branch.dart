import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ui_path.dart';

/// 页面不得零散写 `if (isEInkMode)` 样式分支，E-Ink 降级应由主题与动效 token 自动处理。
class DesignNoInlineEInkBranchRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_no_inline_eink_branch',
    '页面不得零散判断 {0}，E-Ink 降级由主题与 context.m3eMotion 自动处理。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignNoInlineEInkBranchRule()
    : super(
        name: 'design_no_inline_eink_branch',
        description: 'Disallow inline isEInk branches in UI code.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addSimpleIdentifier(this, _Visitor(this, context));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final DesignNoInlineEInkBranchRule rule;
  final RuleContext context;

  static const _names = {'isEInk', 'isEInkMode'};

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    final parent = node.parent;
    if (parent is VariableDeclaration ||
        parent is FunctionDeclaration ||
        parent is MethodDeclaration ||
        parent is FormalParameter) {
      return;
    }
    if (_names.contains(node.name)) {
      rule.reportAtNode(node, arguments: [node.name]);
    }
  }
}
