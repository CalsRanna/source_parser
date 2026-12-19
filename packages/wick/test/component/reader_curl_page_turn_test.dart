import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wick/component/reader/page_turn/page_turn_controller.dart';
import 'package:wick/component/reader/page_turn/shader_page_turn_view.dart';
import 'package:wick/component/reader/reader_turning_mode.dart';

Widget _buildApp({
  required PageTurnController controller,
  required PageTurnMode mode,
}) {
  return MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 400,
        height: 800,
        child: ShaderPageTurnView(
          shaderAsset: 'shader/page_curl.frag',
          controller: controller,
          pageBuilder: (index) => ColoredBox(
            key: ValueKey('page-$index'),
            color: index.isEven ? Colors.white : Colors.black,
            child: Center(child: Text('page $index')),
          ),
          onTapUp: (_) {},
          mode: mode,
          curlBackColor: const Color(0xFFEEEEEE),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('仿真翻页：拖拽未过阈值松手回弹，不翻页', (tester) async {
    final controller = PageTurnController(initialIndex: 1, pageCount: 5);
    await tester.pumpWidget(
      _buildApp(controller: controller, mode: PageTurnMode.curl),
    );

    // 测试画布宽 800：慢速拖动 160px（20%），未过 32% 阈值且速度低 → 回弹。
    await tester.timedDrag(
      find.byType(ShaderPageTurnView),
      const Offset(-160, 0),
      const Duration(milliseconds: 800),
    );
    await tester.pumpAndSettle();

    expect(controller.currentIndex, 1);
  });

  testWidgets('仿真翻页：拖拽超过阈值松手后翻到下一页', (tester) async {
    final controller = PageTurnController(initialIndex: 1, pageCount: 5);
    await tester.pumpWidget(
      _buildApp(controller: controller, mode: PageTurnMode.curl),
    );

    // 拖动 400px（50%），超过 32% 阈值 → 提交。
    await tester.timedDrag(
      find.byType(ShaderPageTurnView),
      const Offset(-400, 0),
      const Duration(milliseconds: 800),
    );
    await tester.pumpAndSettle();

    expect(controller.currentIndex, 2);
  });

  testWidgets('仿真翻页：向后拖拽超过阈值翻到上一页', (tester) async {
    final controller = PageTurnController(initialIndex: 2, pageCount: 5);
    await tester.pumpWidget(
      _buildApp(controller: controller, mode: PageTurnMode.curl),
    );

    await tester.timedDrag(
      find.byType(ShaderPageTurnView),
      const Offset(400, 0),
      const Duration(milliseconds: 800),
    );
    await tester.pumpAndSettle();

    expect(controller.currentIndex, 1);
  });

  testWidgets('仿真翻页：animateToNext 由弹簧动画推进到下一页', (tester) async {
    final controller = PageTurnController(initialIndex: 0, pageCount: 3);
    await tester.pumpWidget(
      _buildApp(controller: controller, mode: PageTurnMode.curl),
    );

    controller.animateToNext();
    await tester.pumpAndSettle();

    expect(controller.currentIndex, 1);
  });

  testWidgets('仿真翻页：jumpToPage 立即跳转并清理动画', (tester) async {
    final controller = PageTurnController(initialIndex: 0, pageCount: 5);
    await tester.pumpWidget(
      _buildApp(controller: controller, mode: PageTurnMode.curl),
    );

    controller.animateToNext();
    await tester.pump(const Duration(milliseconds: 16));
    controller.jumpToPage(3);
    await tester.pumpAndSettle();

    expect(controller.currentIndex, 3);
  });
}
