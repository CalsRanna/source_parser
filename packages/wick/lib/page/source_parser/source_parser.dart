import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/router/router.dart';
import 'package:wick/view_model/source_parser_view_model.dart';

class SourceParser extends StatefulWidget {
  const SourceParser({super.key});

  @override
  State<SourceParser> createState() => _SourceParserState();
}

class _SourceParserState extends State<SourceParser>
    with WidgetsBindingObserver {
  final viewModel = GetIt.instance.get<SourceParserViewModel>();

  @override
  Widget build(BuildContext context) {
    return Watch((_) {
      final config = viewModel.config;
      final lightTheme = AppThemeFactory.buildLight(
        config,
        dynamicScheme: viewModel.dynamicLight.value,
      );
      final darkTheme = AppThemeFactory.buildDark(
        config,
        dynamicScheme: viewModel.dynamicDark.value,
      );
      return MaterialApp.router(
        routerConfig: routerConfig,
        theme: lightTheme,
        darkTheme: darkTheme,
        themeMode: config.eInkMode ? ThemeMode.light : config.themeMode,
        title: '元夕',
        debugShowCheckedModeBanner: false,
      );
    });
  }

  @override
  void didChangePlatformBrightness() {
    viewModel.syncSystemBrightness(
      WidgetsBinding.instance.platformDispatcher.platformBrightness,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    viewModel.initSignals();
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      viewModel.updateScreenSize(MediaQuery.sizeOf(context));
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    viewModel.syncSystemBrightness(
      MediaQuery.platformBrightnessOf(context),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
