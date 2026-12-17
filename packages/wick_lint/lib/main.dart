import 'package:analysis_server_plugin/plugin.dart';
import 'package:analysis_server_plugin/registry.dart';

import 'src/rules/design_import_boundary.dart';
import 'src/rules/design_no_alpha_color.dart';
import 'src/rules/design_no_box_shadow.dart';
import 'src/rules/design_no_raw_divider.dart';
import 'src/rules/design_no_raw_gesture_detector.dart';
import 'src/rules/design_no_raw_progress_indicator.dart';
import 'src/rules/design_no_raw_text_style.dart';
import 'src/rules/design_no_surface_tint.dart';

final plugin = WickDesignPlugin();

class WickDesignPlugin extends Plugin {
  @override
  String get name => 'wick_design_lint';

  @override
  void register(PluginRegistry registry) {
    registry.registerLintRule(DesignImportBoundaryRule());
    registry.registerLintRule(DesignNoAlphaColorRule());
    registry.registerLintRule(DesignNoBoxShadowRule());
    registry.registerLintRule(DesignNoRawDividerRule());
    registry.registerLintRule(DesignNoRawGestureDetectorRule());
    registry.registerLintRule(DesignNoRawProgressIndicatorRule());
    registry.registerLintRule(DesignNoRawTextStyleRule());
    registry.registerLintRule(DesignNoSurfaceTintRule());
  }
}
