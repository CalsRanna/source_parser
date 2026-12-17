import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wick/design/design.dart';

void main() {
  testWidgets('M3EEmptyState 可正常绘制', (tester) async {
    await tester.pumpWidget(
      _wrap(const M3EEmptyState(title: '书架空空如也', subtitle: '去发现页逛逛')),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(find.text('书架空空如也'), findsOneWidget);
  });

  testWidgets('M3E 加载指示器与进度条绘制无异常', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            M3ELoadingIndicator(size: 40),
            SizedBox(height: 16),
            SizedBox(width: 120, child: M3EWavyProgressIndicator(height: 8)),
            SizedBox(height: 16),
            SizedBox(width: 120, child: M3EProgressBar(value: 0.5)),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('M3E 形状头像、按钮与浮动工具栏绘制无异常', (tester) async {
    await tester.pumpWidget(
      _wrap(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            M3ESpringEntrance(
              child: M3EDock(
                child: M3EFloatingToolbar(
                  actions: [
                    M3EToolbarAction(
                      icon: Icons.menu,
                      label: '目录',
                      onTap: () {},
                    ),
                  ],
                ),
              ),
            ),
            const M3EShapeAvatar(
              shape: M3EExpressiveShape.cookie,
              text: '元',
              size: 48,
            ),
            const SizedBox(height: 16),
            M3EExpressiveButton(label: '继续阅读', onPressed: () {}),
            const SizedBox(height: 16),
            M3EFloatingToolbar(
              actions: [
                M3EToolbarAction(icon: Icons.book, label: '目录', onTap: () {}),
              ],
              fab: M3EToolbarFab(icon: Icons.add, label: '添加', onTap: () {}),
            ),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });
  testWidgets('发现页 Hero Carousel 参数可正常绘制', (tester) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          height: 208,
          width: 360,
          child: CarouselView.weighted(
            flexWeights: const [3, 1],
            backgroundColor: M3EColorTokens.transparent,
            elevation: 0,
            enableSplash: false,
            itemClipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(M3ERadius.extraLarge),
            ),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            children: [
              for (var i = 0; i < 3; i++)
                const ColoredBox(color: M3EColorTokens.coverScrim),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('M3ERefreshIndicator 下拉触发刷新并展示表达性加载器', (tester) async {
    var refreshed = false;
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 360,
          height: 400,
          child: M3ERefreshIndicator(
            onRefresh: () async {
              refreshed = true;
              await Future<void>.delayed(const Duration(milliseconds: 10));
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [SizedBox(height: 1000)],
            ),
          ),
        ),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, 320));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.byType(M3ELoadingIndicator), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(refreshed, isTrue);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('系统减弱动画时弹簧组件直接到终态', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemeFactory.buildLight(const AppThemeConfig()),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: Builder(
              builder: (context) {
                expect(context.m3eMotion.enabled, isFalse);
                return Scaffold(
                  body: Column(
                    children: const [
                      M3EExpressiveButton(label: '继续阅读'),
                      M3ESpringEntrance(child: Text('进场')),
                      M3ESpringValue(
                        token: M3ESpringToken.slowSpatial,
                        value: 10,
                        from: 0,
                        builder: _showValue,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('10'), findsOneWidget);
  });
}

Widget _showValue(BuildContext context, double t) => Text('${t.round()}');

Widget _wrap(Widget child) {
  const config = AppThemeConfig();
  return MaterialApp(
    theme: AppThemeFactory.buildLight(config),
    darkTheme: AppThemeFactory.buildDark(config),
    home: Scaffold(body: Center(child: child)),
  );
}
