import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wick/legado/ui/legado_ui_bridge.dart';
import 'package:wick_engine/legado/js/legado_js_host.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';
import 'package:wick_engine/legado/model/book_source.dart';

void main() {
  final engine = LegadoSourceEngine.instance;

  LegadoBookSource makeSource(String url) {
    return LegadoBookSource.fromJson(<String, dynamic>{
      'bookSourceUrl': url,
      'bookSourceName': '桥接测试源',
      'enabledCookieJar': true,
    });
  }

  test('upLoginData 合并登录信息', () async {
    final source = makeSource('https://ui-bridge.example/a');
    engine.sourceBindingsFor(source)['loginInfo'] = jsonEncode({'a': '1'});
    final bridge = LegadoUiBridge(
      navigatorKey: GlobalKey<NavigatorState>(),
      engine: engine,
    );
    await bridge.handle('upLoginData', {
      'source': source.toJson(),
      'data': {'状态': '已登录', 'level': 3},
    });
    final info =
        jsonDecode(engine.sourceBindingsFor(source)['loginInfo'] as String)
            as Map;
    expect(info['a'], '1');
    expect(info['状态'], '已登录');
    expect(info['level'], '3');
  });

  test('reLoginView 调用已注册的刷新回调并支持移除', () async {
    final source = makeSource('https://ui-bridge.example/b');
    final bridge = LegadoUiBridge(
      navigatorKey: GlobalKey<NavigatorState>(),
      engine: engine,
    );
    var refreshed = 0;
    Future<void> handler() async {
      refreshed++;
    }

    bridge.addLoginRefreshHandler(handler);
    await bridge.handle('reLoginView', {'source': source.toJson()});
    expect(refreshed, 1);
    bridge.removeLoginRefreshHandler(handler);
    await bridge.handle('reUiView', {'source': source.toJson()});
    expect(refreshed, 1);
  });

  test('openUrl 调用注入的外部打开实现', () async {
    final opened = <String>[];
    final bridge = LegadoUiBridge(
      navigatorKey: GlobalKey<NavigatorState>(),
      engine: engine,
      openExternalUrl: (url) async {
        opened.add(url);
        return true;
      },
    );
    await bridge.handle('openUrl', {'url': 'https://example.com/book/1'});
    expect(opened, ['https://example.com/book/1']);
  });

  test('runExclusive 串行执行交互动作，异常后队列继续', () async {
    final bridge = LegadoUiBridge(
      navigatorKey: GlobalKey<NavigatorState>(),
      engine: engine,
    );
    final log = <String>[];
    final firstGate = Completer<void>();
    final first = bridge.runExclusive(() async {
      log.add('start-1');
      await firstGate.future;
      log.add('end-1');
    });
    final second = bridge.runExclusive(() async {
      log.add('start-2');
      log.add('end-2');
    });
    await Future<void>.delayed(Duration.zero);
    expect(log, ['start-1']);

    firstGate.complete();
    await Future.wait([first, second]);
    expect(log, ['start-1', 'end-1', 'start-2', 'end-2']);

    await expectLater(
      bridge.runExclusive<void>(() async => throw StateError('boom')),
      throwsStateError,
    );
    expect(await bridge.runExclusive(() async => 42), 42);
  });

  testWidgets('promptVerificationCode 弹出输入框并返回输入内容', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    final bridge = LegadoUiBridge(navigatorKey: navigatorKey, engine: engine);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        home: const Scaffold(body: SizedBox.shrink()),
      ),
    );
    final future = bridge.promptVerificationCode('', LegadoJsHost());
    await tester.pumpAndSettle();
    expect(find.text('请输入验证码'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  1234  ');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(await future, '1234');
  });
}
