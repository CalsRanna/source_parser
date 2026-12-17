import 'package:flutter/material.dart';
import 'package:signals/signals.dart';
import 'package:source_parser/database/source_service.dart';
import 'package:source_parser/legado/source_codec.dart';
import 'package:source_parser/model/source_entity.dart';
import 'package:source_parser/router/router.gr.dart';
import 'package:source_parser/util/dialog_util.dart';

class SourceFormViewModel {
  final source = signal(SourceEntity());
  final rawError = signal('');

  late final title = computed(() => source.value.id == 0 ? '新建书源' : '编辑书源');

  Future<void> destroySource(BuildContext context) async {
    var result = await DialogUtil.confirm('确认删除该书源？', title: '删除书源');
    if (result == true) {
      SourceService().destroySource(source.value.id);
    }
  }

  void initSignals(SourceEntity? source) {
    if (source == null) return;
    this.source.value = source;
  }

  void navigateSourceFormDebugPage(BuildContext context) {
    SourceFormDebugRoute(source: source.value).push(context);
  }

  /// 保存对原始 JSON 的修改：以 `rawSource` 为权威数据回填冗余列。
  void updateRawSource(String raw) {
    try {
      final updated = SourceCodec.updateRawSource(source.value, _decode(raw));
      rawError.value = '';
      source.value = updated;
    } catch (_) {
      rawError.value = 'JSON 格式错误';
    }
  }

  Future<void> storeSource() async {
    var service = SourceService();
    if (source.value.id == 0) {
      await service.addSources([source.value]);
      var updatedSource = await service.getSourceByNameAndUrl(
        source.value.name,
        source.value.url,
      );
      source.value = source.value.copyWith(id: updatedSource.id);
    } else {
      await service.updateSource(source.value);
    }
  }

  void toggleEnabled() {
    source.value = SourceCodec.updateRawSource(
      source.value,
      {'enabled': !source.value.enabled},
    );
  }

  void toggleExploreEnabled() {
    source.value = SourceCodec.updateRawSource(
      source.value,
      {'enabledExplore': !source.value.exploreEnabled},
    );
  }

  Map<String, dynamic> _decode(String raw) {
    final decoded = SourceCodec.tryDecodeRaw(raw);
    if (decoded == null) throw const FormatException('JSON 格式错误');
    return decoded;
  }
}
