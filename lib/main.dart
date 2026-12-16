import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:get_it/get_it.dart';
import 'package:path_provider/path_provider.dart';
import 'package:signals/signals.dart';
import 'package:source_parser/database/service.dart';
import 'package:source_parser/di.dart';
import 'package:source_parser/legado/legado_source_engine.dart';
import 'package:source_parser/legado/webview/webview_flutter_runner.dart';
import 'package:source_parser/page/source_parser/source_parser.dart';
import 'package:source_parser/view_model/app_theme_view_model.dart';

void main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: binding);
  SignalsObserver.instance = null;
  final supportDir = await getApplicationSupportDirectory();
  LegadoSourceEngine.instance.configureStorage(supportDir);
  LegadoSourceEngine.instance.configure(
    webViewRunner: WebViewFlutterLegadoRunner(),
  );
  DI.ensureInitialized();
  await DatabaseService.instance.ensureInitialized();
  // await Config.load();
  await GetIt.instance.get<AppThemeViewModel>().initSignals();
  runApp(SourceParser());
}
