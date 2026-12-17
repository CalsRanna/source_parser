import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

/// 铁律 1 / 5：设计层只允许依赖原生 Flutter、计划内原子包与图标库，
/// 禁止依赖 GetIt、signals、auto_route、database、model 等业务模块或业务文案。
class DesignLayerIsolationRule extends AnalysisRule {
  static const LintCode code = LintCode(
    'design_layer_isolation',
    '设计层（lib/design/）禁止依赖 "{0}"：只允许 flutter/material、hugeicons、material_new_shapes、motor、dynamic_color 等基础依赖。',
    severity: DiagnosticSeverity.WARNING,
  );

  DesignLayerIsolationRule()
    : super(
        name: 'design_layer_isolation',
        description: 'Enforce engineering iron rules 1 & 5 for lib/design.',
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
  static const _allowedPackagePrefixes = [
    'dart:',
    'package:flutter/',
    'package:hugeicons/',
    'package:material_new_shapes/',
    'package:motor/',
    'package:dynamic_color/',
    'package:wick/design/',
  ];

  final DesignLayerIsolationRule rule;
  final RuleContext context;

  _Visitor(this.rule, this.context);

  @override
  void visitExportDirective(ExportDirective node) => _check(node);

  @override
  void visitImportDirective(ImportDirective node) => _check(node);

  void _check(UriBasedDirective node) {
    final path = (context.currentUnit?.file.path ?? '').replaceAll('\\', '/');
    if (!path.contains('/lib/design/')) return;
    final uri = node.uri.stringValue;
    if (uri == null) return;
    // 设计层内部相对路径导入。
    if (!uri.contains(':')) return;
    for (final prefix in _allowedPackagePrefixes) {
      if (uri.startsWith(prefix)) return;
    }
    rule.reportAtNode(node, arguments: [uri]);
  }
}
