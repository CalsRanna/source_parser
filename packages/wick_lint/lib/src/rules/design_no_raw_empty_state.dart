import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ast_utils.dart';
import '../ui_path.dart';

/// 禁止用光秃秃的 `Center(child: Text('空空如也'))` 作为空状态，
/// 必须使用 M3EEmptyState。
class DesignNoRawEmptyStateRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_no_raw_empty_state',
    '禁止用裸 Center(child: Text(...)) 作为空状态，请改用 M3EEmptyState（形状底托 + 图标 + 引导文案 + 行动项）。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignNoRawEmptyStateRule()
    : super(
        name: 'design_no_raw_empty_state',
        description: 'Disallow bare Center(child: Text(...)) empty states.',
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

  final DesignNoRawEmptyStateRule rule;
  final RuleContext context;

  static const _layoutWrappers = {'Column', 'Row', 'Wrap'};
  static const _singleChildWrappers = {
    'Padding',
    'SizedBox',
    'ConstrainedBox',
    'Container',
    'FittedBox',
    'DefaultTextStyle',
    'Center',
    'Align',
    'Expanded',
    'Flexible',
    'Opacity',
    'ClipRRect',
    'SafeArea',
  };

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    final name = createdTypeName(node);
    if (name == 'Center') {
      // Center 始终居中。
    } else if (name == 'Align') {
      final alignment = namedArgumentValue(node.argumentList, 'alignment');
      if (alignment != null &&
          !isPrefixedMember(alignment, 'Alignment', 'center')) {
        return;
      }
    } else {
      return;
    }
    final child = namedArgumentValue(node.argumentList, 'child');
    if (child != null && _isBareTextSubtree(child)) {
      rule.reportAtNode(node);
    }
  }

  /// 子树里只有文本（可包若干纯布局容器），不含图标/按钮/图片等任何其他组件。
  bool _isBareTextSubtree(Expression expression) {
    if (expression is! InstanceCreationExpression) return false;
    final name = createdTypeName(expression);
    if (name == 'Text' || name == 'RichText') return true;
    if (_layoutWrappers.contains(name)) {
      final children = namedArgumentValue(expression.argumentList, 'children');
      if (children is ListLiteral && children.elements.isNotEmpty) {
        return children.elements.every(
          (el) => el is Expression && _isBareTextSubtree(el),
        );
      }
      return false;
    }
    if (_singleChildWrappers.contains(name)) {
      final child = namedArgumentValue(expression.argumentList, 'child');
      return child != null && _isBareTextSubtree(child);
    }
    return false;
  }
}
