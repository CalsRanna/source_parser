import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:source_parser/legado/legado_source_engine.dart';
import 'package:source_parser/legado/login/legado_login_manager.dart';
import 'package:source_parser/legado/model/book_source.dart';
import 'package:source_parser/legado/source_codec.dart';
import 'package:source_parser/legado/ui/legado_ui_bridge.dart';
import 'package:source_parser/page/source_form_page.dart/source_login_page.dart';

import 'quickjs_test_helper.dart';

void main() {
  setUpAll(ensureQuickJsLibrary);

  testWidgets('登录表单支持 select/toggle 与按钮 action', (tester) async {
    const url = 'https://login-page-widget.example/';
    final raw = <String, dynamic>{
      'bookSourceUrl': url,
      'bookSourceName': '测试登录源',
      'loginUrl': '<js>function doSave() { '
          "source.putLoginInfo(JSON.stringify({saved: result.user, "
          'mode: result.mode, toggle: result.toggle})); }</js>',
      'loginUi': jsonEncode([
        {
          'name': 'user',
          'type': 'text',
          'default': 'alice',
        },
        {
          'name': 'mode',
          'type': 'select',
          'chars': ['A', 'B'],
          'default': 'A',
        },
        {
          'name': 'toggle',
          'type': 'toggle',
          'chars': ['关', '开'],
          'default': '关',
        },
        {
          'name': '保存',
          'type': 'button',
          'action': 'doSave()',
        },
      ]),
    };
    final model = LegadoBookSource.fromJson(raw);
    final entity = SourceCodec.fromLegado(model);
    addTearDown(() => LegadoLoginManager().logout(model));

    await tester.pumpWidget(
      MaterialApp(home: SourceLoginPage(source: entity)),
    );
    await tester.pumpAndSettle();

    expect(find.text('登录 · 测试登录源'), findsOneWidget);
    expect(find.text('保存'), findsOneWidget);
    expect(find.text('toggle：关'), findsOneWidget);

    await tester.tap(find.text('toggle：关'));
    await tester.pump();
    expect(find.text('toggle：开'), findsOneWidget);

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    final info = jsonDecode(
      LegadoSourceEngine.instance.sourceBindingsFor(model)['loginInfo']
          as String,
    ) as Map;
    expect(info['saved'], 'alice');
    expect(info['mode'], 'A');
    expect(info['toggle'], '开');
  });

  testWidgets('upLoginData 与 reLoginView 刷新登录页字段', (tester) async {
    const url = 'https://login-page-widget-2.example/';
    final raw = <String, dynamic>{
      'bookSourceUrl': url,
      'bookSourceName': '动态登录源',
      'loginUrl': '<js>function refreshMe() { '
          "java.upLoginData({'状态': '已登录'}); "
          'java.reLoginView(false); }</js>',
      'loginUi': '@js: var status = '
          "source.getLoginInfoMap()['状态'] || '未登录'; "
          'JSON.stringify(['
          "{type: 'label', name: '状态：' + status}, "
          "{type: 'button', name: '刷新', action: 'refreshMe()'}"
          ']);',
    };
    final model = LegadoBookSource.fromJson(raw);
    final entity = SourceCodec.fromLegado(model);
    final bridge = LegadoUiBridge(
      navigatorKey: GlobalKey<NavigatorState>(),
      engine: LegadoSourceEngine.instance,
    );
    LegadoUiBridge.instance = bridge;
    LegadoSourceEngine.instance.uiHandler = bridge.dispatch;
    addTearDown(() {
      if (identical(LegadoUiBridge.instance, bridge)) {
        LegadoUiBridge.instance = null;
        LegadoSourceEngine.instance.uiHandler = null;
      }
      LegadoLoginManager().logout(model);
    });

    await tester.pumpWidget(
      MaterialApp(home: SourceLoginPage(source: entity)),
    );
    await tester.pumpAndSettle();
    expect(find.text('状态：未登录'), findsOneWidget);

    await tester.tap(find.text('刷新'));
    await tester.pumpAndSettle();
    expect(find.text('状态：已登录'), findsOneWidget);
  });
}
