import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:get_it/get_it.dart';
import 'package:path_provider/path_provider.dart';
import 'package:signals/signals.dart';
import 'package:wick/database/service.dart';
import 'package:wick/di.dart';
import 'package:wick/legado/ui/legado_ui_bridge.dart';
import 'package:wick/legado/webview/legado_web_view_page.dart';
import 'package:wick/legado/webview/webview_flutter_runner.dart';
import 'package:wick/page/source_parser/source_parser.dart';
import 'package:wick/router/router.dart';
import 'package:wick/view_model/app_theme_view_model.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';
import 'package:wick_engine/legado/webview/legado_web_view_runner.dart';

void main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: binding);
  SignalsObserver.instance = null;
  final supportDir = await getApplicationSupportDirectory();
  LegadoSourceEngine.instance.configureStorage(supportDir);
  LegadoSourceEngine.instance.configure(
    webViewRunner: WebViewFlutterLegadoRunner(
      interactiveHandler: (request) {
        Future<LegadoWebViewResult> present() =>
            presentLegadoWebViewPage(globalKey, request);
        final bridge = LegadoUiBridge.instance;
        return bridge == null ? present() : bridge.runExclusive(present);
      },
    ),
  );
  final uiBridge = LegadoUiBridge(navigatorKey: globalKey);
  LegadoUiBridge.instance = uiBridge;
  LegadoSourceEngine.instance.uiHandler = uiBridge.dispatch;
  LegadoSourceEngine.instance.verificationCodeHandler =
      uiBridge.promptVerificationCode;
  DI.ensureInitialized();
  await DatabaseService.instance.ensureInitialized();
  // await Config.load();
  await GetIt.instance.get<AppThemeViewModel>().initSignals();
  runApp(SourceParser());
}
