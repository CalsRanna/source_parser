import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../ui_path.dart';

/// 业务 UI 不得绕过 `package:wick/design/design.dart` 直接导入设计系统底层库。
class DesignImportBoundaryRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_import_boundary',
    'UI 代码不得直接导入设计系统底层库 "{0}"，请通过 package:wick/design/design.dart 使用门面组件。',
    correctionMessage: "改用 import 'package:wick/design/design.dart'。",
    severity: DiagnosticSeverity.WARNING,
  );

  DesignImportBoundaryRule()
    : super(
        name: 'design_import_boundary',
        description:
            'Disallow direct imports of design-system primitives in UI code.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final visitor = _Visitor(this, context);
    registry.addImportDirective(this, visitor);
    registry.addExportDirective(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  static const _blocked = [
    'package:material_new_shapes/',
    'package:motor/',
    'package:dynamic_color/',
  ];

  final DesignImportBoundaryRule rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitExportDirective(ExportDirective node) => _check(node);

  @override
  void visitImportDirective(ImportDirective node) => _check(node);

  void _check(UriBasedDirective node) {
    final path = context.currentUnit?.file.path ?? '';
    if (!isDesignManagedPath(path)) return;
    final uri = node.uri.stringValue;
    if (uri == null) return;
    for (final prefix in _blocked) {
      if (uri.startsWith(prefix)) {
        rule.reportAtNode(node, arguments: [uri]);
        return;
      }
    }
    // 业务 UI 只能通过 design.dart 门面使用设计系统，不得直接引用内部文件。
    if (uri.startsWith('package:wick/design/') &&
        uri != 'package:wick/design/design.dart') {
      rule.reportAtNode(node, arguments: [uri]);
    }
  }
}
