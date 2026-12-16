import 'dart:convert';

import 'package:signals/signals_flutter.dart';
import 'package:source_parser/database/source_service.dart';
import 'package:source_parser/model/explore.dart';
import 'package:source_parser/schema/source.dart';
import 'package:source_parser/util/parser.dart';
import 'package:source_parser/view_model/app_setting_view_model.dart';

class ExploreViewModel {
  final exploreBooks = signal<List<ExploreResult>>([]);
  final loading = signal(false);
  final settingViewModel = AppSettingViewModel();
  final _sourceService = SourceService();

  Future<void> initSignals() async {
    loading.value = true;
    await _loadExploreBooks();
    loading.value = false;
  }

  Future<void> refresh() async {
    await _loadExploreBooks();
  }

  Future<void> _loadExploreBooks() async {
    await settingViewModel.initSignals();
    final sourceId = settingViewModel.setting.value?.exploreSource ?? 0;
    if (sourceId == 0) {
      exploreBooks.value = [];
      return;
    }

    final sourceEntity = await _sourceService.getBookSource(sourceId);

    // Convert SourceEntity to Source
    final source = Source.fromJson(sourceEntity.toJson());

    final exploreJsonString = source.exploreJson;
    if (!source.isLegado && exploreJsonString.isEmpty) {
      exploreBooks.value = [];
      return;
    }

    final setting = settingViewModel.setting.value;
    final duration = Duration(hours: setting?.cacheDuration.floor() ?? 4);
    final timeout = Duration(milliseconds: setting?.timeout ?? 30000);
    final maxConcurrent = setting?.maxConcurrent.floor() ?? 16;

    final results = await Parser.getExplore(
      source,
      duration,
      timeout,
      maxConcurrent,
    );

    if (!source.isLegado) {
      final exploreJson = jsonDecode(exploreJsonString);
      results.sort((a, b) {
        final aOrder = exploreJson
            .indexWhere((config) => config['title'])
            .toList()
            .indexOf(a.title);
        final bOrder = exploreJson
            .indexWhere((config) => config['title'])
            .toList()
            .indexOf(b.title);
        return aOrder.compareTo(bOrder);
      });
    }

    exploreBooks.value = results;
  }
}
