import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';

class ProfileDarkModeSwitch extends StatelessWidget {
  final bool darkMode;
  final void Function()? onModeChanged;

  const ProfileDarkModeSwitch({
    super.key,
    required this.darkMode,
    this.onModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      tooltip: darkMode ? '切换到浅色模式' : '切换到深色模式',
      icon: M3ESpringValue(
        token: M3ESpringToken.fastSpatial,
        value: darkMode ? 1.0 : 0.0,
        builder: (context, t) {
          return Transform.rotate(
            angle: t.clamp(0.0, 1.0) * math.pi / 2,
            child: Icon(
              darkMode
                  ? HugeIcons.strokeRoundedSun03
                  : HugeIcons.strokeRoundedMoon02,
              size: 20,
            ),
          );
        },
      ),
      onPressed: onModeChanged == null
          ? null
          : () {
              M3EHaptics.selection();
              onModeChanged!();
            },
    );
  }
}
