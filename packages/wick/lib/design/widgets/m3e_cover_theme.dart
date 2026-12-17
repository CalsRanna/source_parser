import 'package:flutter/material.dart';

import '../foundation/m3e_color_tokens.dart';
import '../foundation/m3e_context_ext.dart';

/// 封面驱动的局部动态取色（DESIGN.md §2.2）。
///
/// 仅包裹详情页局部 Theme；封面失败、关闭开关或墨水屏模式下自动回退全局主题。
class M3ECoverTheme extends StatefulWidget {
  final ImageProvider image;
  final Widget child;

  const M3ECoverTheme({super.key, required this.image, required this.child});

  @override
  State<M3ECoverTheme> createState() => _M3ECoverThemeState();
}

class _M3ECoverThemeState extends State<M3ECoverTheme> {
  Future<Color?>? _future;
  Object? _lastImageKey;

  @override
  Widget build(BuildContext context) {
    final future = _future;
    if (future == null) return widget.child;
    return FutureBuilder<Color?>(
      future: future,
      builder: (context, snapshot) {
        final seed = snapshot.data;
        if (seed == null) return widget.child;
        final theme = Theme.of(context);
        final scheme = M3EColorTokens.coverScheme(
          seed: seed,
          brightness: theme.brightness,
        );
        return Theme(
          data: theme.copyWith(
            colorScheme: scheme,
            scaffoldBackgroundColor: scheme.surface,
          ),
          child: widget.child,
        );
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appearance = context.m3eAppearance;
    final motion = context.m3eMotion;
    if (appearance.coverDynamicColor && !motion.eInk) {
      final key = widget.image.toString();
      if (_future == null || _lastImageKey != key) {
        _lastImageKey = key;
        _future = M3EColorTokens.fromCoverImage(widget.image);
      }
    } else {
      _future = null;
    }
  }

  @override
  void didUpdateWidget(covariant M3ECoverTheme oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image.toString() != widget.image.toString()) {
      _future = null;
      _lastImageKey = null;
    }
  }
}
