import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';
import 'package:wick_design_lint/src/rules/design_import_boundary.dart';
import 'package:wick_design_lint/src/rules/design_no_alpha_color.dart';
import 'package:wick_design_lint/src/rules/design_no_box_shadow.dart';
import 'package:wick_design_lint/src/rules/design_no_raw_divider.dart';
import 'package:wick_design_lint/src/rules/design_no_raw_gesture_detector.dart';
import 'package:wick_design_lint/src/rules/design_no_raw_progress_indicator.dart';
import 'package:wick_design_lint/src/rules/design_no_raw_text_style.dart';
import 'package:wick_design_lint/src/rules/design_no_surface_tint.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(DesignImportBoundaryInPageTest);
    defineReflectiveTests(DesignImportBoundaryInDesignTest);
    defineReflectiveTests(DesignNoAlphaColorTest);
    defineReflectiveTests(DesignNoBoxShadowTest);
    defineReflectiveTests(DesignNoRawDividerTest);
    defineReflectiveTests(DesignNoRawGestureDetectorTest);
    defineReflectiveTests(DesignNoRawProgressIndicatorTest);
    defineReflectiveTests(DesignNoRawTextStyleTest);
    defineReflectiveTests(DesignNoSurfaceTintTest);
  });
}

abstract class _PageRuleTest extends AnalysisRuleTest {
  @override
  String get testFileName => 'page/sample.dart';
}

@reflectiveTest
class DesignImportBoundaryInPageTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignImportBoundaryRule();
    newPackage('material_new_shapes')
      ..addFile('lib/material.dart', 'class Material { Material(); }');
    newPackage('motor')..addFile('lib/motor.dart', 'class Motor { Motor(); }');
    newPackage('wick')..addFile('lib/design/design.dart', 'class Design {}');
    super.setUp();
  }

  void test_blocksDirectShapeImport() async {
    const code =
        "import 'package:material_new_shapes/material.dart';\nMaterial m = Material();\n";
    await assertDiagnostics(code, [
      lint(0, code.indexOf(';') + 1, messageContainsAll: ['material_new_shapes']),
    ]);
  }

  void test_blocksDirectMotorImport() async {
    const code =
        "import 'package:motor/motor.dart';\nMotor m = Motor();\n";
    await assertDiagnostics(code, [
      lint(0, code.indexOf(';') + 1, messageContainsAll: ['motor/motor.dart']),
    ]);
  }

  void test_allowsDesignFacadeImport() async {
    await assertNoDiagnostics(
      "import 'package:wick/design/design.dart';\nDesign d = Design();\n",
    );
  }
}

@reflectiveTest
class DesignImportBoundaryInDesignTest extends AnalysisRuleTest {
  @override
  String get testFileName => 'design/design.dart';

  @override
  void setUp() {
    rule = DesignImportBoundaryRule();
    newPackage('material_new_shapes')
      ..addFile('lib/material.dart', 'class Material { Material(); }');
    super.setUp();
  }

  void test_designSystemMayImportPrimitives() async {
    await assertNoDiagnostics(
      "import 'package:material_new_shapes/material.dart';\nMaterial m = Material();\n",
    );
  }
}

@reflectiveTest
class DesignNoAlphaColorTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignNoAlphaColorRule();
    super.setUp();
  }

  void test_flagsWithValuesAlpha() async {
    const code = '''
class Color {
  Color withValues({double? alpha}) => this;
}
Color f(Color onSurface) => onSurface.withValues(alpha: 0.5);
''';
    final expr = 'onSurface.withValues(alpha: 0.5)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }

  void test_ignoresWithValuesWithoutAlpha() async {
    await assertNoDiagnostics('''
class Color {
  Color withValues({double? red}) => this;
}
Color f(Color onSurface) => onSurface.withValues(red: 1);
''');
  }
}

@reflectiveTest
class DesignNoBoxShadowTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignNoBoxShadowRule();
    super.setUp();
  }

  void test_flagsBoxShadow() async {
    const code = '''
class BoxShadow { BoxShadow(); }
BoxShadow build() => BoxShadow();
''';
    await assertDiagnostics(code, [lint(code.lastIndexOf('BoxShadow()'), 11)]);
  }
}

@reflectiveTest
class DesignNoRawDividerTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignNoRawDividerRule();
    super.setUp();
  }

  void test_flagsDivider() async {
    const code = '''
class Divider { const Divider(); }
const d = Divider();
''';
    await assertDiagnostics(code, [lint(code.lastIndexOf('Divider()'), 9)]);
  }
}

@reflectiveTest
class DesignNoRawGestureDetectorTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignNoRawGestureDetectorRule();
    super.setUp();
  }

  void test_flagsGestureDetector() async {
    const code = '''
class GestureDetector { GestureDetector(); }
GestureDetector build() => GestureDetector();
''';
    await assertDiagnostics(code, [
      lint(code.lastIndexOf('GestureDetector()'), 17),
    ]);
  }
}

@reflectiveTest
class DesignNoRawProgressIndicatorTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignNoRawProgressIndicatorRule();
    super.setUp();
  }

  void test_flagsCircularProgressIndicator() async {
    const code = '''
class CircularProgressIndicator { CircularProgressIndicator(); }
CircularProgressIndicator build() => CircularProgressIndicator();
''';
    await assertDiagnostics(code, [
      lint(code.lastIndexOf('CircularProgressIndicator();'), 27),
    ]);
  }

  void test_flagsLinearProgressIndicator() async {
    const code = '''
class LinearProgressIndicator { LinearProgressIndicator(); }
LinearProgressIndicator build() => LinearProgressIndicator();
''';
    await assertDiagnostics(code, [
      lint(code.lastIndexOf('LinearProgressIndicator();'), 25,
          messageContainsAll: ['LinearProgressIndicator']),
    ]);
  }
}

@reflectiveTest
class DesignNoRawTextStyleTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignNoRawTextStyleRule();
    super.setUp();
  }

  void test_flagsHardCodedFontSize() async {
    const code = '''
class TextStyle { const TextStyle({double? fontSize}); }
const style = TextStyle(fontSize: 14);
''';
    final expr = 'TextStyle(fontSize: 14)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }

  void test_allowsTextStyleWithoutFontSize() async {
    await assertNoDiagnostics('''
class TextStyle { const TextStyle({FontWeight? fontWeight}); }
class FontWeight { const FontWeight(); }
const style = TextStyle(fontWeight: FontWeight());
''');
  }
}

@reflectiveTest
class DesignNoSurfaceTintTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignNoSurfaceTintRule();
    super.setUp();
  }

  void test_flagsSurfaceTintProperty() async {
    const code = '''
class ColorScheme { int get surfaceTint => 0; }
int f(ColorScheme c) => c.surfaceTint;
''';
    final expr = 'c.surfaceTint';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }

  void test_flagsSurfaceTintNamedArgument() async {
    const code = '''
class ThemeData { ThemeData({int? surfaceTint}); }
ThemeData build() => ThemeData(surfaceTint: 1);
''';
    final expr = 'surfaceTint: 1';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }
}
