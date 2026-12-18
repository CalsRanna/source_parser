import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wick/design/design.dart';
import 'package:wick/legado/ui/legado_ui_bridge.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/page/search/component/search_blocked_sources_sheet.dart';
import 'package:wick/page/search/component/search_blocked_status_row.dart';
import 'package:wick/page/search/search_blocked_source.dart';
import 'package:wick_engine/legado/interaction/legado_interaction_scope.dart';

Widget _app(Widget child) {
  return MaterialApp(
    theme: AppThemeFactory.buildLight(const AppThemeConfig()),
    home: Scaffold(body: child),
  );
}

SourceEntity _source(String name, String url) {
  return SourceEntity()
    ..name = name
    ..url = url
    ..rawSource = '{"bookSourceUrl":"$url"}';
}

void main() {
  testWidgets('搜索状态行展示待处理数量与书源摘要，点击触发回调', (tester) async {
    var tapped = false;
    final items = [
      SearchBlockedSource(
        source: _source('源甲', 'https://a.example'),
        kind: LegadoInteractionKind.login,
      ),
      SearchBlockedSource(
        source: _source('源乙', 'https://b.example'),
        kind: LegadoInteractionKind.captcha,
      ),
      SearchBlockedSource(
        source: _source('源丙', 'https://c.example'),
        kind: LegadoInteractionKind.browser,
      ),
    ];
    await tester.pumpWidget(
      _app(
        SearchBlockedStatusRow(
          items: items,
          onTap: () => tapped = true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    expect(find.text('3 个书源需要登录或验证'), findsOneWidget);
    expect(find.text('源甲、源乙 等 3 个书源 · 已暂时跳过'), findsOneWidget);

    await tester.tap(find.text('3 个书源需要登录或验证'));
    await tester.pump();
    expect(tapped, isTrue);
  });

  testWidgets('搜索状态行在无待处理书源时不占位', (tester) async {
    await tester.pumpWidget(
      _app(const SearchBlockedStatusRow(items: [])),
    );
    expect(find.byType(M3ESegmentedListTile), findsNothing);
  });

  testWidgets('底部表单列出书源及类型，点击条目回传处理回调', (tester) async {
    SearchBlockedSource? resolved;
    final items = [
      SearchBlockedSource(
        source: _source('需要登录源', 'https://login.example'),
        kind: LegadoInteractionKind.login,
      ),
      SearchBlockedSource(
        source: _source('网页验证源', 'https://browser.example'),
        kind: LegadoInteractionKind.browser,
      ),
    ];
    await tester.pumpWidget(
      _app(
        SingleChildScrollView(
          child: SearchBlockedSourcesSheet(
            items: items,
            onResolve: (item) async => resolved = item,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    expect(find.text('需要登录或验证的书源'), findsOneWidget);
    expect(find.text('需要登录源'), findsOneWidget);
    expect(find.text('需要登录'), findsOneWidget);
    expect(find.text('网页验证源'), findsOneWidget);
    expect(find.text('需要网页验证'), findsOneWidget);

    await tester.tap(find.text('网页验证源'));
    await tester.pump();
    expect(resolved?.kind, LegadoInteractionKind.browser);
  });

  testWidgets('UI 桥接的 Toast 短时间相同文案去重并替换旧提示', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    final bridge = LegadoUiBridge(navigatorKey: navigatorKey);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        home: const Scaffold(body: SizedBox.shrink()),
      ),
    );
    await bridge.handle('toast', {'text': '重复提示'});
    await bridge.handle('toast', {'text': '重复提示'});
    await tester.pump();
    expect(find.text('重复提示'), findsOneWidget);

    await bridge.handle('toast', {'text': '新提示'});
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // 新提示替换旧提示，而不是排队等待。
    expect(find.text('重复提示'), findsNothing);
    expect(find.text('新提示'), findsOneWidget);
  });
}
