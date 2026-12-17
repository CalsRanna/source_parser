import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';
import 'package:wick_lint/src/rules/design_import_boundary.dart';
import 'package:wick_lint/src/rules/design_layer_isolation.dart';
import 'package:wick_lint/src/rules/design_theme_factory_only.dart';
import 'package:wick_lint/src/rules/design_tokens_via_theme_extension.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(DesignLayerIsolationTest);
    defineReflectiveTests(DesignLayerIsolationAllowedTest);
    defineReflectiveTests(DesignThemeFactoryOnlyTest);
    defineReflectiveTests(DesignThemeFactoryAllowedTest);
    defineReflectiveTests(DesignTokensViaThemeExtensionTest);
    defineReflectiveTests(DesignImportBoundaryDynamicColorTest);
  });
}

@reflectiveTest
class DesignLayerIsolationTest extends AnalysisRuleTest {
  @override
  String get testFileName => 'design/widgets/sample.dart';

  @override
  void setUp() {
    rule = DesignLayerIsolationRule();
    newPackage('get_it')..addFile('lib/get_it.dart', 'class GetIt {}');
    newPackage('wick')..addFile('lib/model/book.dart', 'class Book {}');
    newPackage('wick')..addFile('lib/design/design.dart', 'class Design {}');
    super.setUp();
  }

  void test_blocksGetIt() async {
    const code = "import 'package:get_it/get_it.dart';\nGetIt? g;\n";
    await assertDiagnostics(code, [
      lint(0, code.indexOf(';') + 1, messageContainsAll: ['get_it']),
    ]);
  }

  void test_blocksBusinessModel() async {
    const code = "import 'package:wick/model/book.dart';\nBook? b;\n";
    await assertDiagnostics(code, [
      lint(0, code.indexOf(';') + 1, messageContainsAll: ['model/book.dart']),
    ]);
  }
}

@reflectiveTest
class DesignLayerIsolationAllowedTest extends AnalysisRuleTest {
  @override
  String get testFileName => 'design/widgets/sample.dart';

  @override
  void setUp() {
    rule = DesignLayerIsolationRule();
    newPackage('material_new_shapes')
      ..addFile('lib/material.dart', 'class Shape {}');
    newPackage('motor')..addFile('lib/motor.dart', 'class Motion {}');
    newPackage('dynamic_color')
      ..addFile('lib/dynamic_color.dart', 'class DynamicColor {}');
    newPackage('hugeicons')..addFile('lib/hugeicons.dart', 'class Icon {}');
    newPackage('flutter')..addFile('lib/material.dart', 'class Widget {}');
    super.setUp();
  }

  void test_allowsFlutterAndAtomicPackages() async {
    await assertNoDiagnostics('''
import 'package:flutter/material.dart';
import 'package:material_new_shapes/material.dart';
import 'package:motor/motor.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:hugeicons/hugeicons.dart';
Widget? w;
Shape? s;
Motion? m;
DynamicColor? d;
Icon? i;
''');
  }
}

@reflectiveTest
class DesignThemeFactoryOnlyTest extends AnalysisRuleTest {
  @override
  String get testFileName => 'page/sample.dart';

  @override
  void setUp() {
    rule = DesignThemeFactoryOnlyRule();
    super.setUp();
  }

  void test_flagsThemeDataOutsideFactory() async {
    const code =
        'class ThemeData { ThemeData(); }\nObject f() => ThemeData();\n';
    const expr = 'ThemeData()';
    await assertDiagnostics(code, [
      lint(code.lastIndexOf(expr), expr.length),
    ]);
  }
}

@reflectiveTest
class DesignThemeFactoryAllowedTest extends AnalysisRuleTest {
  @override
  String get testFileName => 'design/foundation/app_theme_factory.dart';

  @override
  void setUp() {
    rule = DesignThemeFactoryOnlyRule();
    super.setUp();
  }

  void test_allowsFactory() async {
    await assertNoDiagnostics(
      'class ThemeData { ThemeData(); }\nObject f() => ThemeData();\n',
    );
  }
}

@reflectiveTest
class DesignTokensViaThemeExtensionTest extends AnalysisRuleTest {
  @override
  String get testFileName => 'page/sample.dart';

  @override
  void setUp() {
    rule = DesignTokensViaThemeExtensionRule();
    super.setUp();
  }

  void test_flagsLegacyStaticMotion() async {
    const code =
        'class M3EMotion { static Object standard = Object(); }\n'
        'Object f() => M3EMotion.standard;\n';
    const expr = 'M3EMotion.standard';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }

  void test_allowsContextExtension() async {
    await assertNoDiagnostics('''
class BuildContext { Object get m3eMotion => Object(); }
Object f(BuildContext context) => context.m3eMotion;
''');
  }
}

@reflectiveTest
class DesignImportBoundaryDynamicColorTest extends AnalysisRuleTest {
  @override
  String get testFileName => 'page/sample.dart';

  @override
  void setUp() {
    rule = DesignImportBoundaryRule();
    newPackage('dynamic_color')
      ..addFile('lib/dynamic_color.dart', 'class DynamicColor {}');
    super.setUp();
  }

  void test_blocksDynamicColorInBusinessUi() async {
    const code =
        "import 'package:dynamic_color/dynamic_color.dart';\nDynamicColor? d;\n";
    await assertDiagnostics(code, [
      lint(0, code.indexOf(';') + 1, messageContainsAll: ['dynamic_color']),
    ]);
  }
}
