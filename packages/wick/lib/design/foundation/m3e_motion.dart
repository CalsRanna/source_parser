import 'package:flutter/animation.dart';

/// M3 Expressive 动效 token。统一由设计系统提供，业务页不得写死 Curves / Duration。
class M3EMotion {
  static const Curve spatial = Curves.easeOutCubic;
  static const Curve effects = Curves.easeInOutCubicEmphasized;
  static const Curve linear = Curves.linear;

  static const Duration fast = Duration(milliseconds: 200);
  static const Duration standard = Duration(milliseconds: 300);
}
