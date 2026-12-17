import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wick/database/service.dart';
import 'package:wick/database/setting_service.dart';
import 'package:wick/database/source_service.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/view_model/app_setting_view_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('wick_settings_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    await DatabaseService.instance.ensureInitialized();
  });

  tearDown(() async {
    await DatabaseService.instance.laconic.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('迁移后 settings 表可用，且能加载书源并保存发现源', () async {
    expect(await SettingService().getSetting(), isNull);

    await SourceService().addSources([
      SourceEntity()
        ..name = '测试书源'
        ..url = 'https://example.com'
        ..enabled = true
        ..exploreEnabled = true
        ..rawSource = '{"bookSourceUrl":"https://example.com"}',
    ]);

    final viewModel = AppSettingViewModel();
    await viewModel.initSignals();

    expect(viewModel.setting.value, isNotNull);
    expect(viewModel.sources.value, hasLength(1));
    expect(viewModel.sources.value.single.exploreEnabled, isTrue);

    final sourceId = viewModel.sources.value.single.id;
    await viewModel.updateExploreSource(sourceId);

    final reloaded = AppSettingViewModel();
    await reloaded.initSignals();
    expect(reloaded.setting.value?.exploreSource, sourceId);
    expect(reloaded.sources.value, hasLength(1));
  });
}
