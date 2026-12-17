import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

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
      tooltip: '夜间模式',
      icon: Icon(
        darkMode
            ? HugeIcons.strokeRoundedSun03
            : HugeIcons.strokeRoundedMoon02,
        size: 20,
      ),
      onPressed: onModeChanged,
    );
  }
}
