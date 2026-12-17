import 'package:flutter/material.dart';

class M3EBreakpoints {
  static const double medium = 600;
  static const double expanded = 840;
  static const double expandedContentMaxWidth = 840;
  static const double mediumContentMaxWidth = 720;

  /// 列表/表单页面内容最大宽度（Compact 不限宽）。
  static double? contentMaxWidth(double width) {
    switch (of(width)) {
      case M3EWindowSize.compact:
        return null;
      case M3EWindowSize.medium:
        return mediumContentMaxWidth;
      case M3EWindowSize.expanded:
        return expandedContentMaxWidth;
    }
  }

  /// 书架网格列数：Compact 3 / Medium 5 / Expanded 自适应约 116dp 一列（6~8）。
  static int gridColumns(double width) {
    switch (of(width)) {
      case M3EWindowSize.compact:
        return 3;
      case M3EWindowSize.medium:
        return 5;
      case M3EWindowSize.expanded:
        final columns = (width / 116).floor();
        return columns.clamp(6, 8);
    }
  }

  /// 页面左右安全边距：Compact 16dp / Medium & Expanded 24dp。
  static double horizontalPadding(double width) {
    return of(width) == M3EWindowSize.compact ? 16 : 24;
  }

  static M3EWindowSize of(double width) {
    if (width >= expanded) return M3EWindowSize.expanded;
    if (width >= medium) return M3EWindowSize.medium;
    return M3EWindowSize.compact;
  }

  static M3EWindowSize ofContext(BuildContext context) =>
      of(MediaQuery.sizeOf(context).width);
}

class M3EResponsiveContent extends StatelessWidget {
  final Widget child;
  final double? maxWidth;

  const M3EResponsiveContent({super.key, required this.child, this.maxWidth});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final limit = maxWidth ?? M3EBreakpoints.contentMaxWidth(width);
    if (limit == null) return child;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: limit),
        child: child,
      ),
    );
  }
}

/// M3 Window Size Classes（DESIGN.md §5.2）。
enum M3EWindowSize { compact, medium, expanded }
