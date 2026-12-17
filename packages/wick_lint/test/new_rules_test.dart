import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';
import 'package:wick_lint/src/rules/design_appbar_no_scrolled_under_elevation.dart';
import 'package:wick_lint/src/rules/design_icon_button_needs_label.dart';
import 'package:wick_lint/src/rules/design_icon_source_and_size.dart';
import 'package:wick_lint/src/rules/design_import_boundary.dart';
import 'package:wick_lint/src/rules/design_motion_token_only.dart';
import 'package:wick_lint/src/rules/design_nav_labels_visible.dart';
import 'package:wick_lint/src/rules/design_no_box_shadow.dart';
import 'package:wick_lint/src/rules/design_no_hardcoded_color.dart';
import 'package:wick_lint/src/rules/design_no_inline_eink_branch.dart';
import 'package:wick_lint/src/rules/design_no_legacy_bottom_bar.dart';
import 'package:wick_lint/src/rules/design_no_raw_empty_state.dart';
import 'package:wick_lint/src/rules/design_no_raw_gesture_detector.dart';
import 'package:wick_lint/src/rules/design_no_raw_ink_well.dart';
import 'package:wick_lint/src/rules/design_no_raw_text_style.dart';
import 'package:wick_lint/src/rules/design_no_shrink_tap_target.dart';
import 'package:wick_lint/src/rules/design_radius_scale_only.dart';
import 'package:wick_lint/src/rules/design_sheet_drag_handle.dart';
import 'package:wick_lint/src/rules/design_snackbar_floating.dart';
import 'package:wick_lint/src/rules/design_spacing_scale_only.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(DesignNoHardcodedColorTest);
    defineReflectiveTests(DesignMotionTokenOnlyTest);
    defineReflectiveTests(DesignNoInlineEInkBranchTest);
    defineReflectiveTests(DesignNoRawEmptyStateTest);
    defineReflectiveTests(DesignNoLegacyBottomBarTest);
    defineReflectiveTests(DesignNoShrinkTapTargetTest);
    defineReflectiveTests(DesignIconButtonNeedsLabelTest);
    defineReflectiveTests(DesignNavLabelsVisibleTest);
    defineReflectiveTests(DesignSnackbarFloatingTest);
    defineReflectiveTests(DesignSheetDragHandleTest);
    defineReflectiveTests(DesignAppBarNoScrolledUnderElevationTest);
    defineReflectiveTests(DesignRadiusScaleOnlyTest);
    defineReflectiveTests(DesignSpacingScaleOnlyTest);
    defineReflectiveTests(DesignIconSourceAndSizeTest);
    defineReflectiveTests(DesignBoxShadowExtendedTest);
    defineReflectiveTests(DesignRawTextStyleExtendedTest);
    defineReflectiveTests(DesignImportBoundaryDesignSubpathTest);
    defineReflectiveTests(DesignRawGestureDetectorExtendedTest);
    defineReflectiveTests(DesignNoRawInkWellTest);
  });
}

@reflectiveTest
class DesignAppBarNoScrolledUnderElevationTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignAppBarNoScrolledUnderElevationRule();
    super.setUp();
  }

  void test_allowsZero() async {
    await assertNoDiagnostics(
      'class AppBar { AppBar({double? scrolledUnderElevation}); }\n'
      'Object f() => AppBar(scrolledUnderElevation: 0);\n',
    );
  }

  void test_flagsMissingValue() async {
    const code =
        'class AppBar { AppBar({double? scrolledUnderElevation}); }\n'
        'Object f() => AppBar();\n';
    const expr = 'AppBar()';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }

  void test_flagsNonZeroValue() async {
    const code =
        'class AppBar { AppBar({double? scrolledUnderElevation}); }\n'
        'Object f() => AppBar(scrolledUnderElevation: 3);\n';
    const expr = 'AppBar(scrolledUnderElevation: 3)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }
}

@reflectiveTest
class DesignBoxShadowExtendedTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignNoBoxShadowRule();
    super.setUp();
  }

  void test_allowsZeroElevation() async {
    await assertNoDiagnostics(
      'class Material { Material({double? elevation, Object? child}); }\n'
      'Object f() => Material(elevation: 0, child: 1);\n',
    );
  }

  void test_flagsMaterialElevation() async {
    const code =
        'class Material { Material({double? elevation, Object? child}); }\n'
        'Object f() => Material(elevation: 2, child: 1);\n';
    const expr = 'Material(elevation: 2, child: 1)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }

  void test_flagsShadowColor() async {
    const code =
        'class Card { Card({Object? shadowColor}); }\n'
        'Object f() => Card(shadowColor: 1);\n';
    const expr = 'Card(shadowColor: 1)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }
}

@reflectiveTest
class DesignIconButtonNeedsLabelTest extends _PageRuleTest {
  static const _stubs = '''
class IconButton { IconButton({Object? icon, String? tooltip}); }
class Semantics { Semantics({String? label, Object? child}); }
''';

  @override
  void setUp() {
    rule = DesignIconButtonNeedsLabelRule();
    super.setUp();
  }

  void test_allowsSemanticsAncestor() async {
    final code =
        '$_stubs\nObject f() => Semantics(label: \'搜索\', child: IconButton(icon: 1));\n';
    await assertNoDiagnostics(code);
  }

  void test_allowsTooltip() async {
    final code =
        '$_stubs\nObject f() => IconButton(icon: 1, tooltip: \'搜索\');\n';
    await assertNoDiagnostics(code);
  }

  void test_flagsIconButtonWithoutLabel() async {
    final code = '$_stubs\nObject f() => IconButton(icon: 1);\n';
    const expr = 'IconButton(icon: 1)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }
}

@reflectiveTest
class DesignIconSourceAndSizeTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignIconSourceAndSizeRule();
    super.setUp();
  }

  void test_allowsScaleSize() async {
    await assertNoDiagnostics(
      'class Icon { Icon({double? size}); }\nObject f() => Icon(size: 24);\n',
    );
  }

  void test_flagsMaterialIcons() async {
    const code =
        'class Icons { static Object add = Object(); }\n'
        'Object f() => Icons.add;\n';
    const expr = 'Icons.add';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }

  void test_flagsOffScaleIconSize() async {
    const code =
        'class Icon { Icon({double? size}); }\n'
        'Object f() => Icon(size: 22);\n';
    final offset = code.indexOf('22');
    await assertDiagnostics(code, [lint(offset, 2)]);
  }
}

@reflectiveTest
class DesignImportBoundaryDesignSubpathTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignImportBoundaryRule();
    newPackage('wick')
      ..addFile('lib/design/design.dart', 'class Design {}')
      ..addFile('lib/design/foundation/motion.dart', 'class Motion {}');
    super.setUp();
  }

  void test_allowsDesignFacade() async {
    await assertNoDiagnostics(
      "import 'package:wick/design/design.dart';\nDesign d = Design();\n",
    );
  }

  void test_blocksDesignInternalFile() async {
    const code =
        "import 'package:wick/design/foundation/motion.dart';\n"
        'Motion m = Motion();\n';
    await assertDiagnostics(code, [
      lint(0, code.indexOf(';') + 1, messageContainsAll: ['motion.dart']),
    ]);
  }
}

@reflectiveTest
class DesignMotionTokenOnlyTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignMotionTokenOnlyRule();
    super.setUp();
  }

  void test_allowsTokenDrivenDuration() async {
    await assertNoDiagnostics('''
class AnimatedOpacity {
  AnimatedOpacity({required Object? duration, required double opacity, Object? child});
}
Object f(Object motion, Object c) =>
    AnimatedOpacity(duration: motion, opacity: 1, child: c);
''');
  }

  void test_flagsCurves() async {
    const code =
        'class Curves { static Object easeInOut = Object(); }\n'
        'Object f() => Curves.easeInOut;\n';
    const expr = 'Curves.easeInOut';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }

  void test_flagsFixedDurationOnAnimatedWidget() async {
    const code = '''
class Duration { Duration({int? seconds}); }
class AnimatedOpacity {
  AnimatedOpacity({required Object? duration, required double opacity, Object? child});
}
Object f(Object c) => AnimatedOpacity(duration: Duration(seconds: 1), opacity: 1, child: c);
''';
    const expr =
        'AnimatedOpacity(duration: Duration(seconds: 1), opacity: 1, child: c)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }
}

@reflectiveTest
class DesignNavLabelsVisibleTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignNavLabelsVisibleRule();
    super.setUp();
  }

  void test_flagsAlwaysHide() async {
    const code =
        'class NavigationDestinationLabelBehavior { static Object alwaysHide = Object(); }\n'
        'Object f() => NavigationDestinationLabelBehavior.alwaysHide;\n';
    const expr = 'NavigationDestinationLabelBehavior.alwaysHide';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }
}

@reflectiveTest
class DesignNoHardcodedColorTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignNoHardcodedColorRule();
    super.setUp();
  }

  void test_allowsTransparent() async {
    await assertNoDiagnostics(
      'class Colors { static Object transparent = Object(); }\n'
      'Object f() => Colors.transparent;\n',
    );
  }

  void test_flagsColorConstructor() async {
    const code =
        'class Color { Color(int v); }\nColor f() => Color(0xFF000000);\n';
    const expr = 'Color(0xFF000000)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }

  void test_flagsColorsMember() async {
    const code =
        'class Colors { static Object grey = Object(); }\n'
        'Object f() => Colors.grey;\n';
    const expr = 'Colors.grey';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }

  void test_flagsWithOpacity() async {
    const code =
        'class Color { Color withOpacity(double v) => this; }\n'
        'Color f(Color c) => c.withOpacity(0.5);\n';
    const expr = 'c.withOpacity(0.5)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }
}

@reflectiveTest
class DesignNoInlineEInkBranchTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignNoInlineEInkBranchRule();
    super.setUp();
  }

  void test_flagsInlineBranch() async {
    const code = 'bool isEInkMode = true;\nObject f() => isEInkMode ? 1 : 0;\n';
    final usage = code.lastIndexOf('isEInkMode');
    await assertDiagnostics(code, [lint(usage, 'isEInkMode'.length)]);
  }
}

@reflectiveTest
class DesignNoLegacyBottomBarTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignNoLegacyBottomBarRule();
    super.setUp();
  }

  void test_flagsBottomAppBar() async {
    const code =
        'class BottomAppBar { BottomAppBar(); }\nObject f() => BottomAppBar();\n';
    const expr = 'BottomAppBar()';
    await assertDiagnostics(code, [lint(code.lastIndexOf(expr), expr.length)]);
  }

  void test_flagsEndContained() async {
    const code =
        'class FloatingActionButtonLocation { static Object endContained = Object(); }\n'
        'Object f() => FloatingActionButtonLocation.endContained;\n';
    const expr = 'FloatingActionButtonLocation.endContained';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }
}

@reflectiveTest
class DesignNoRawEmptyStateTest extends _PageRuleTest {
  static const _stubs = '''
class Text { Text(String s); }
class Icon { Icon(Object o); }
class Column { Column({List<Object>? children}); }
class Center { Center({Object? child}); }
class Align { Align({Object? alignment, Object? child}); }
class Alignment { static final center = Alignment(); }
''';

  @override
  void setUp() {
    rule = DesignNoRawEmptyStateRule();
    super.setUp();
  }

  void test_allowsEmptyStateWithIconAndText() async {
    final code =
        '$_stubs\nObject f() => Center(child: Column(children: [Icon(1), Text(\'空\')]));\n';
    await assertNoDiagnostics(code);
  }

  void test_flagsBareCenterText() async {
    final code = '$_stubs\nObject f() => Center(child: Text(\'空空如也\'));\n';
    const expr = 'Center(child: Text(\'空空如也\'))';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }

  void test_flagsCenteredAlignText() async {
    final code =
        '$_stubs\nObject f() => Align(alignment: Alignment.center, child: Text(\'空\'));\n';
    const expr = 'Align(alignment: Alignment.center, child: Text(\'空\'))';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }
}

@reflectiveTest
class DesignNoShrinkTapTargetTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignNoShrinkTapTargetRule();
    super.setUp();
  }

  void test_flagsShrinkWrap() async {
    const code =
        'class MaterialTapTargetSize { static Object shrinkWrap = Object(); }\n'
        'Object f() => MaterialTapTargetSize.shrinkWrap;\n';
    const expr = 'MaterialTapTargetSize.shrinkWrap';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }
}

@reflectiveTest
class DesignRadiusScaleOnlyTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignRadiusScaleOnlyRule();
    super.setUp();
  }

  void test_allowsTokenRadius() async {
    await assertNoDiagnostics(
      'class BorderRadius { static BorderRadius circular(double r) => BorderRadius(); }\n'
      'BorderRadius f() => BorderRadius.circular(16);\n',
    );
  }

  void test_flagsOffScaleRadius() async {
    const code =
        'class BorderRadius { static BorderRadius circular(double r) => BorderRadius(); }\n'
        'BorderRadius f() => BorderRadius.circular(13);\n';
    const expr = 'BorderRadius.circular(13)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }
}

@reflectiveTest
class DesignRawGestureDetectorExtendedTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignNoRawGestureDetectorRule();
    super.setUp();
  }

  void test_flagsRawGestureDetector() async {
    const code =
        'class RawGestureDetector { RawGestureDetector({Object? child}); }\n'
        'Object f() => RawGestureDetector(child: 1);\n';
    const expr = 'RawGestureDetector(child: 1)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }
}

@reflectiveTest
class DesignNoRawInkWellTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignNoRawInkWellRule();
    super.setUp();
  }

  void test_flagsRawInkWell() async {
    const code =
        'class InkWell { InkWell({Object? child, Object? onTap}); }\n'
        'Object f() => InkWell(child: 1);\n';
    const expr = 'InkWell(child: 1)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }

  void test_flagsRawInkResponse() async {
    const code =
        'class InkResponse { InkResponse({Object? child}); }\n'
        'Object f() => InkResponse(child: 1);\n';
    const expr = 'InkResponse(child: 1)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }

  void test_allowsM3EInkWell() async {
    await assertNoDiagnostics(
      'class M3EInkWell { M3EInkWell({Object? child}); }\n'
      'Object f() => M3EInkWell(child: 1);\n',
    );
  }
}

@reflectiveTest
class DesignRawTextStyleExtendedTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignNoRawTextStyleRule();
    super.setUp();
  }

  void test_allowsTabularFiguresCopyWith() async {
    await assertNoDiagnostics(
      'class TextStyle { TextStyle(); TextStyle copyWith({Object? fontFeatures}) => this; }\n'
      'Object f(TextStyle s) => s.copyWith(fontFeatures: 1);\n',
    );
  }

  void test_flagsCopyWithFontSize() async {
    const code =
        'class TextStyle { TextStyle(); TextStyle copyWith({double? fontSize}) => this; }\n'
        'Object f(TextStyle s) => s.copyWith(fontSize: 13);\n';
    const expr = 's.copyWith(fontSize: 13)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }

  void test_flagsHardcodedColor() async {
    const code =
        'class TextStyle { TextStyle({Object? color}); }\n'
        'Object f() => TextStyle(color: 1);\n';
    const expr = 'TextStyle(color: 1)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }
}

@reflectiveTest
class DesignSheetDragHandleTest extends _PageRuleTest {
  static const _stubs = '''
class ModalBottomSheet { ModalBottomSheet({bool? showDragHandle, Object? builder}); }
Object showModalBottomSheet({Object? context, Object? builder, bool? showDragHandle}) => 0;
''';

  @override
  void setUp() {
    rule = DesignSheetDragHandleRule();
    super.setUp();
  }

  void test_allowsExplicitTrue() async {
    final code =
        '$_stubs\nObject f() => showModalBottomSheet(context: 1, builder: 2, showDragHandle: true);\n';
    await assertNoDiagnostics(code);
  }

  void test_flagsExplicitFalse() async {
    final code =
        '$_stubs\nObject f() => ModalBottomSheet(showDragHandle: false, builder: 1);\n';
    const expr = 'ModalBottomSheet(showDragHandle: false, builder: 1)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }

  void test_flagsShowModalBottomSheetWithoutHandle() async {
    final code =
        '$_stubs\nObject f() => showModalBottomSheet(context: 1, builder: 2);\n';
    const expr = 'showModalBottomSheet(context: 1, builder: 2)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }
}

@reflectiveTest
class DesignSnackbarFloatingTest extends _PageRuleTest {
  static const _stubs = '''
class SnackBar { SnackBar({Object? content, Object? behavior}); }
class SnackBarBehavior { static Object floating = Object(); static Object fixed = Object(); }
''';

  @override
  void setUp() {
    rule = DesignSnackbarFloatingRule();
    super.setUp();
  }

  void test_allowsFloating() async {
    final code =
        '$_stubs\nObject f() => SnackBar(content: 1, behavior: SnackBarBehavior.floating);\n';
    await assertNoDiagnostics(code);
  }

  void test_flagsFixedBehavior() async {
    final code =
        '$_stubs\nObject f() => SnackBar(content: 1, behavior: SnackBarBehavior.fixed);\n';
    const expr = 'SnackBar(content: 1, behavior: SnackBarBehavior.fixed)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }

  void test_flagsMissingBehavior() async {
    final code = '$_stubs\nObject f() => SnackBar(content: 1);\n';
    const expr = 'SnackBar(content: 1)';
    await assertDiagnostics(code, [lint(code.indexOf(expr), expr.length)]);
  }
}

@reflectiveTest
class DesignSpacingScaleOnlyTest extends _PageRuleTest {
  @override
  void setUp() {
    rule = DesignSpacingScaleOnlyRule();
    super.setUp();
  }

  void test_allowsScaleValues() async {
    await assertNoDiagnostics('''
class EdgeInsets { EdgeInsets.all(double v); }
class SizedBox { SizedBox({double? width, double? height}); }
Object a() => EdgeInsets.all(16);
Object b() => SizedBox(height: 6);
''');
  }

  void test_flagsOffScaleEdgeInsets() async {
    const code =
        'class EdgeInsets { EdgeInsets.all(double v); }\n'
        'Object f() => EdgeInsets.all(10);\n';
    final offset = code.indexOf('10');
    await assertDiagnostics(code, [lint(offset, 2)]);
  }
}

abstract class _PageRuleTest extends AnalysisRuleTest {
  @override
  String get testFileName => 'page/sample.dart';
}
