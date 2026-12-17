import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ast_utils.dart';
import '../ui_path.dart';

/// ModalBottomSheet 默认必须开启顶部 DragHandle。
class DesignSheetDragHandleRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_sheet_drag_handle',
    'ModalBottomSheet / showModalBottomSheet 必须显式设置 showDragHandle: true。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignSheetDragHandleRule()
    : super(
        name: 'design_sheet_drag_handle',
        description: 'Require drag handle on modal bottom sheets.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final visitor = _Visitor(this, context);
    registry.addInstanceCreationExpression(this, visitor);
    registry.addMethodInvocation(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  final DesignSheetDragHandleRule rule;

  final RuleContext context;
  _Visitor(this.rule, this.context);

  bool get _isManaged {
    final path = context.currentUnit?.file.path ?? '';
    return isDesignManagedPath(path);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (!_isManaged) return;
    if (createdTypeName(node) != 'ModalBottomSheet') return;
    _check(node.argumentList, node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (!_isManaged) return;
    if (node.methodName.name != 'showModalBottomSheet') return;
    _check(node.argumentList, node);
  }

  void _check(ArgumentList arguments, AstNode node) {
    final handle = namedArgumentValue(arguments, 'showDragHandle');
    final enabled = handle is BooleanLiteral && handle.value;
    if (!enabled) rule.reportAtNode(node);
  }
}
