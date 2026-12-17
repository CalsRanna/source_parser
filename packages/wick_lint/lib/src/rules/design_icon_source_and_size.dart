import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ast_utils.dart';
import '../ui_path.dart';

/// 图标统一使用 HugeIcons，尺寸落在 14/16/18/20/24/28/32 阶梯上。
class DesignIconSourceAndSizeRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_icon_source_and_size',
    '图标规范违规：{0}。请统一使用 HugeIcons，尺寸按 14/16/18/20/24/28/32 阶梯。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignIconSourceAndSizeRule()
    : super(
        name: 'design_icon_source_and_size',
        description: 'Enforce HugeIcons and the icon size scale.',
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
  static const _sizeScale = {14, 16, 18, 20, 24, 28, 32};

  final DesignIconSourceAndSizeRule rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  bool get _isManaged {
    final path = context.currentUnit?.file.path ?? '';
    return isDesignManagedPath(path);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (!_isManaged) return;
    final name = createdTypeName(node);
    if (name != 'Icon' && !name.startsWith('HugeIcon')) return;
    final size = namedArgumentValue(node.argumentList, 'size');
    if (size == null) return;
    final value = numericLiteralValue(size);
    if (value == null) return;
    if (!_sizeScale.contains(value)) {
      rule.reportAtNode(size, arguments: ['图标尺寸 $value 不在标准阶梯内']);
    }
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (!_isManaged) return;
    if (node.prefix.name == 'Icons' || node.prefix.name == 'CupertinoIcons') {
      rule.reportAtNode(
        node,
        arguments: ['使用了 ${node.prefix.name}.${node.identifier.name}'],
      );
    }
  }
}
