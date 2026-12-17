import 'package:analysis_server_plugin/plugin.dart';
import 'package:analysis_server_plugin/registry.dart';

import 'src/rules/design_appbar_no_scrolled_under_elevation.dart';
import 'src/rules/design_icon_button_needs_label.dart';
import 'src/rules/design_icon_source_and_size.dart';
import 'src/rules/design_import_boundary.dart';
import 'src/rules/design_layer_isolation.dart';
import 'src/rules/design_motion_token_only.dart';
import 'src/rules/design_nav_labels_visible.dart';
import 'src/rules/design_no_alpha_color.dart';
import 'src/rules/design_no_box_shadow.dart';
import 'src/rules/design_no_hardcoded_color.dart';
import 'src/rules/design_no_inline_eink_branch.dart';
import 'src/rules/design_no_legacy_bottom_bar.dart';
import 'src/rules/design_no_raw_divider.dart';
import 'src/rules/design_no_raw_empty_state.dart';
import 'src/rules/design_no_raw_gesture_detector.dart';
import 'src/rules/design_no_raw_ink_well.dart';
import 'src/rules/design_no_raw_progress_indicator.dart';
import 'src/rules/design_no_raw_text_style.dart';
import 'src/rules/design_no_shrink_tap_target.dart';
import 'src/rules/design_no_surface_tint.dart';
import 'src/rules/design_radius_scale_only.dart';
import 'src/rules/design_sheet_drag_handle.dart';
import 'src/rules/design_snackbar_floating.dart';
import 'src/rules/design_spacing_scale_only.dart';
import 'src/rules/design_theme_factory_only.dart';
import 'src/rules/design_tokens_via_theme_extension.dart';

final plugin = WickDesignPlugin();

class WickDesignPlugin extends Plugin {
  @override
  String get name => 'wick_lint';

  @override
  void register(PluginRegistry registry) {
    registry.registerLintRule(DesignImportBoundaryRule());
    registry.registerLintRule(DesignNoAlphaColorRule());
    registry.registerLintRule(DesignNoBoxShadowRule());
    registry.registerLintRule(DesignNoRawDividerRule());
    registry.registerLintRule(DesignNoRawGestureDetectorRule());
    registry.registerLintRule(DesignNoRawInkWellRule());
    registry.registerLintRule(DesignNoRawProgressIndicatorRule());
    registry.registerLintRule(DesignNoRawTextStyleRule());
    registry.registerLintRule(DesignNoSurfaceTintRule());
    registry.registerLintRule(DesignAppBarNoScrolledUnderElevationRule());
    registry.registerLintRule(DesignIconButtonNeedsLabelRule());
    registry.registerLintRule(DesignIconSourceAndSizeRule());
    registry.registerLintRule(DesignMotionTokenOnlyRule());
    registry.registerLintRule(DesignNavLabelsVisibleRule());
    registry.registerLintRule(DesignNoHardcodedColorRule());
    registry.registerLintRule(DesignNoInlineEInkBranchRule());
    registry.registerLintRule(DesignNoLegacyBottomBarRule());
    registry.registerLintRule(DesignNoRawEmptyStateRule());
    registry.registerLintRule(DesignNoShrinkTapTargetRule());
    registry.registerLintRule(DesignRadiusScaleOnlyRule());
    registry.registerLintRule(DesignSheetDragHandleRule());
    registry.registerLintRule(DesignSnackbarFloatingRule());
    registry.registerLintRule(DesignSpacingScaleOnlyRule());
    registry.registerLintRule(DesignLayerIsolationRule());
    registry.registerLintRule(DesignThemeFactoryOnlyRule());
    registry.registerLintRule(DesignTokensViaThemeExtensionRule());
  }
}
