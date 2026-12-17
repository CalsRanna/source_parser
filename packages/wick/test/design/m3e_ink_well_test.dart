import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wick/design/design.dart';

Widget _app(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ?? AppThemeFactory.buildLight(const AppThemeConfig()),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('AppThemeFactory 点击反馈', () {
    test('默认主题使用 InkRipple 与低透明度状态层', () {
      final theme = AppThemeFactory.buildLight(const AppThemeConfig());
      expect(theme.splashFactory, same(InkRipple.splashFactory));
      expect(theme.highlightColor, Colors.transparent);
      expect(
        theme.splashColor,
        M3EColorTokens.applyOpacity(theme.colorScheme.primary, 0.10),
      );
      expect(
        theme.hoverColor,
        M3EColorTokens.applyOpacity(theme.colorScheme.onSurface, 0.08),
      );
      expect(
        theme.focusColor,
        M3EColorTokens.applyOpacity(theme.colorScheme.onSurface, 0.10),
      );
    });

    test('暗色主题同样使用 InkRipple', () {
      final theme = AppThemeFactory.buildDark(const AppThemeConfig());
      expect(theme.splashFactory, same(InkRipple.splashFactory));
    });

    test('E-Ink 主题关闭所有点击反馈颜色', () {
      final theme = AppThemeFactory.buildLight(
        const AppThemeConfig(eInkMode: true),
      );
      expect(theme.splashFactory, same(NoSplash.splashFactory));
      expect(theme.splashColor, Colors.transparent);
      expect(theme.highlightColor, Colors.transparent);
      expect(theme.hoverColor, Colors.transparent);
      expect(theme.focusColor, Colors.transparent);
    });
  });

  testWidgets('M3EInkWell 默认圆角下发给 InkWell 且不绘制水波纹', (tester) async {
    await tester.pumpWidget(
      _app(
        M3EInkWell(onTap: () {}, child: const SizedBox(width: 120, height: 48)),
      ),
    );
    final ink = tester.widget<InkWell>(find.byType(InkWell));
    expect(ink.borderRadius, BorderRadius.circular(M3ERadius.medium));
    expect(ink.splashFactory, same(NoSplash.splashFactory));
    expect(ink.highlightColor, Colors.transparent);
  });

  testWidgets('M3EInkWell 开启水波纹时使用 InkRipple', (tester) async {
    await tester.pumpWidget(
      _app(
        M3EInkWell(
          onTap: () {},
          showRipple: true,
          child: const SizedBox(width: 120, height: 48),
        ),
      ),
    );
    final ink = tester.widget<InkWell>(find.byType(InkWell));
    expect(ink.splashFactory, same(InkRipple.splashFactory));
  });

  testWidgets('M3EInkWell 按压时在不透明子节点之上绘制状态层', (tester) async {
    final theme = AppThemeFactory.buildLight(const AppThemeConfig());
    final layerColor = M3EColorTokens.applyOpacity(
      theme.colorScheme.onSurface,
      0.10,
    );
    Finder layerFinder() => find.byWidgetPredicate(
      (widget) =>
          widget is DecoratedBox &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).color == layerColor,
    );

    await tester.pumpWidget(
      _app(
        M3EInkWell(
          onTap: () {},
          child: const ColoredBox(
            color: Colors.white,
            child: SizedBox(width: 120, height: 48),
          ),
        ),
        theme: theme,
      ),
    );
    expect(layerFinder(), findsNothing);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(M3EInkWell)),
    );
    await tester.pump();
    expect(layerFinder(), findsOneWidget);

    await gesture.up();
    // InkWell 为快速点击保留约 100ms 的按压状态延迟。
    await tester.pump(const Duration(milliseconds: 200));
    expect(layerFinder(), findsNothing);
  });

  testWidgets('E-Ink 下 M3EInkWell 不显示状态层', (tester) async {
    final theme = AppThemeFactory.buildLight(
      const AppThemeConfig(eInkMode: true),
    );
    final layerColor = M3EColorTokens.applyOpacity(
      theme.colorScheme.onSurface,
      0.10,
    );
    Finder layerFinder() => find.byWidgetPredicate(
      (widget) =>
          widget is DecoratedBox &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).color == layerColor,
    );

    await tester.pumpWidget(
      _app(
        M3EInkWell(onTap: () {}, child: const SizedBox(width: 120, height: 48)),
        theme: theme,
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(M3EInkWell)),
    );
    await tester.pump();
    expect(layerFinder(), findsNothing);
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 200));
  });
}
