import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ui_path.dart';

/// 业务页禁止直接使用裸 `CircularProgressIndicator` / `LinearProgressIndicator`。
class DesignNoRawProgressIndicatorRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_no_raw_progress_indicator',
    '禁止直接使用裸 {0}，请改用 LoadingIndicator / M3EWavyProgressIndicator。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignNoRawProgressIndicatorRule()
      : super(
          name: 'design_no_raw_progress_indicator',
          description: 'Disallow raw progress indicators in UI code.',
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

  final DesignNoRawProgressIndicatorRule rule;
  final RuleContext context;

  static const _names = {
    'CircularProgressIndicator',
    'LinearProgressIndicator',
  };

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final path = (context.currentUnit?.file.path ?? '').replaceAll('\\', '/');
    if (!isDesignManagedPath(path)) return;
    // LoadingIndicator 门面自身实现。
    if (path.endsWith('/lib/widget/loading.dart')) return;
    final name = node.constructorName.type.name.lexeme;
    if (_names.contains(name)) {
      rule.reportAtNode(node, arguments: [name]);
    }
  }
}
