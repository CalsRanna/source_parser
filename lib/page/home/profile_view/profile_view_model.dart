import 'package:flutter/material.dart';
import 'package:signals/signals.dart';
import 'package:signals/signals_flutter.dart' hide signal;
import 'package:wick/config/config.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/database/book_service.dart';
import 'package:wick/page/developer_page/analysis_bottom_sheet.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/util/shared_preference_util.dart';
import 'package:wick_ai/wick_ai.dart';

class ProfileViewModel {
  final enableDeveloperMode = signal(false);
  final analyzing = signal(false);
  final analysis = signal('');
  final analyzed = signal(false);

  Future<void> analyze(BuildContext context) async {
    var sheet = Watch(
      (_) => AnalysisBottomSheet(
        content: analysis.value,
        loading: analyzing.value,
      ),
    );
    showModalBottomSheet(
      builder: (_) => sheet,
      context: context,
      showDragHandle: true,
    );
    if (analyzed.value) return;
    analyzing.value = true;
    var books = await BookService().getBooks();
    var content = books.map((book) => book.toJson()).toList();
    try {
      final apiKey = await SharedPreferenceUtil.getAiApiKey();
      final baseUrl = await SharedPreferenceUtil.getAiBaseUrl();
      final model = await SharedPreferenceUtil.getAiModel();
      final ai = WickAi(
        AiConfig(
          apiKey: apiKey.isEmpty ? Config.apiKey : apiKey,
          baseUrl: baseUrl.isEmpty ? Config.baseUrl : baseUrl,
          model: model.isEmpty ? Config.model : model,
        ),
      );
      analysis.value = await ai.analyzeBooks(
        promptTemplate: StringConfig.aiAnalyzePrompt,
        content: content.toString(),
      );
      analyzing.value = false;
      analyzed.value = true;
    } catch (e) {
      analyzing.value = false;
      analysis.value = e.toString();
    }
  }

  Future<void> initSignals() async {
    enableDeveloperMode.value = await SharedPreferenceUtil.getDeveloperMode();
  }

  Future<void> navigateAboutPage(BuildContext context) async {
    var developerModel = await AboutRoute().push<bool>(context);
    if (developerModel == true) {
      enableDeveloperMode.value = true;
      await SharedPreferenceUtil.setDeveloperMode(true);
    }
  }

  Future<void> navigateDeveloperPage(BuildContext context) async {
    var developerModel = await DeveloperRoute().push<bool>(context);
    if (developerModel == false) {
      enableDeveloperMode.value = false;
      await SharedPreferenceUtil.setDeveloperMode(false);
    }
  }
}
