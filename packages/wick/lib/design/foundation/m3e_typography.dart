import 'package:flutter/material.dart';

/// M3 Expressive 30 级排版中的 15 级 Emphasized 扩展（DESIGN.md §3）。
class M3ETypography extends ThemeExtension<M3ETypography> {
  final TextStyle displayLargeEmphasized;
  final TextStyle displayMediumEmphasized;
  final TextStyle displaySmallEmphasized;
  final TextStyle headlineLargeEmphasized;
  final TextStyle headlineMediumEmphasized;
  final TextStyle headlineSmallEmphasized;
  final TextStyle titleLargeEmphasized;
  final TextStyle titleMediumEmphasized;
  final TextStyle titleSmallEmphasized;
  final TextStyle bodyLargeEmphasized;
  final TextStyle bodyMediumEmphasized;
  final TextStyle bodySmallEmphasized;
  final TextStyle labelLargeEmphasized;
  final TextStyle labelMediumEmphasized;
  final TextStyle labelSmallEmphasized;

  const M3ETypography({
    required this.displayLargeEmphasized,
    required this.displayMediumEmphasized,
    required this.displaySmallEmphasized,
    required this.headlineLargeEmphasized,
    required this.headlineMediumEmphasized,
    required this.headlineSmallEmphasized,
    required this.titleLargeEmphasized,
    required this.titleMediumEmphasized,
    required this.titleSmallEmphasized,
    required this.bodyLargeEmphasized,
    required this.bodyMediumEmphasized,
    required this.bodySmallEmphasized,
    required this.labelLargeEmphasized,
    required this.labelMediumEmphasized,
    required this.labelSmallEmphasized,
  });

  factory M3ETypography.fromTextTheme(TextTheme t) {
    TextStyle base(TextStyle? s) => s ?? const TextStyle();
    return M3ETypography(
      displayLargeEmphasized: base(
        t.displayLarge,
      ).copyWith(fontWeight: FontWeight.w700),
      displayMediumEmphasized: base(
        t.displayMedium,
      ).copyWith(fontWeight: FontWeight.w700),
      displaySmallEmphasized: base(
        t.displaySmall,
      ).copyWith(fontWeight: FontWeight.w700),
      headlineLargeEmphasized: base(
        t.headlineLarge,
      ).copyWith(fontWeight: FontWeight.w700),
      headlineMediumEmphasized: base(
        t.headlineMedium,
      ).copyWith(fontWeight: FontWeight.w700),
      headlineSmallEmphasized: base(
        t.headlineSmall,
      ).copyWith(fontWeight: FontWeight.w700),
      titleLargeEmphasized: base(
        t.titleLarge,
      ).copyWith(fontWeight: FontWeight.w600),
      titleMediumEmphasized: base(
        t.titleMedium,
      ).copyWith(fontWeight: FontWeight.w600),
      titleSmallEmphasized: base(
        t.titleSmall,
      ).copyWith(fontWeight: FontWeight.w600),
      bodyLargeEmphasized: base(
        t.bodyLarge,
      ).copyWith(fontWeight: FontWeight.w500),
      bodyMediumEmphasized: base(
        t.bodyMedium,
      ).copyWith(fontWeight: FontWeight.w500),
      bodySmallEmphasized: base(
        t.bodySmall,
      ).copyWith(fontWeight: FontWeight.w500),
      labelLargeEmphasized: base(
        t.labelLarge,
      ).copyWith(fontWeight: FontWeight.w600),
      labelMediumEmphasized: base(
        t.labelMedium,
      ).copyWith(fontWeight: FontWeight.w600),
      labelSmallEmphasized: base(
        t.labelSmall,
      ).copyWith(fontWeight: FontWeight.w600),
    );
  }

  @override
  M3ETypography copyWith({TextTheme? basedOn}) {
    if (basedOn != null) return M3ETypography.fromTextTheme(basedOn);
    return this;
  }

  @override
  M3ETypography lerp(M3ETypography? other, double t) {
    if (other == null) return this;
    TextStyle l(TextStyle a, TextStyle b) => TextStyle.lerp(a, b, t) ?? a;
    return M3ETypography(
      displayLargeEmphasized: l(
        displayLargeEmphasized,
        other.displayLargeEmphasized,
      ),
      displayMediumEmphasized: l(
        displayMediumEmphasized,
        other.displayMediumEmphasized,
      ),
      displaySmallEmphasized: l(
        displaySmallEmphasized,
        other.displaySmallEmphasized,
      ),
      headlineLargeEmphasized: l(
        headlineLargeEmphasized,
        other.headlineLargeEmphasized,
      ),
      headlineMediumEmphasized: l(
        headlineMediumEmphasized,
        other.headlineMediumEmphasized,
      ),
      headlineSmallEmphasized: l(
        headlineSmallEmphasized,
        other.headlineSmallEmphasized,
      ),
      titleLargeEmphasized: l(titleLargeEmphasized, other.titleLargeEmphasized),
      titleMediumEmphasized: l(
        titleMediumEmphasized,
        other.titleMediumEmphasized,
      ),
      titleSmallEmphasized: l(titleSmallEmphasized, other.titleSmallEmphasized),
      bodyLargeEmphasized: l(bodyLargeEmphasized, other.bodyLargeEmphasized),
      bodyMediumEmphasized: l(bodyMediumEmphasized, other.bodyMediumEmphasized),
      bodySmallEmphasized: l(bodySmallEmphasized, other.bodySmallEmphasized),
      labelLargeEmphasized: l(labelLargeEmphasized, other.labelLargeEmphasized),
      labelMediumEmphasized: l(
        labelMediumEmphasized,
        other.labelMediumEmphasized,
      ),
      labelSmallEmphasized: l(labelSmallEmphasized, other.labelSmallEmphasized),
    );
  }
}
