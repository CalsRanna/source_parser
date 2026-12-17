import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:signals/signals.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/database/source_service.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick/page/source_page/source_bottom_sheet.dart';
import 'package:wick/page/source_page/source_import_alert_dialog.dart';
import 'package:wick/page/source_page/source_import_bottom_sheet.dart';
import 'package:wick/page/source_page/source_import_loading_dialog.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/util/dialog_util.dart';
import 'package:wick/util/parser.dart';
import 'package:wick/util/string_extension.dart';
import 'package:wick_engine/legado/source_codec.dart';

class SourceViewModel {
  final sources = signal(<SourceEntity>[]);
  final newSources = signal(<SourceEntity>[]);
  final oldSources = signal(<SourceEntity>[]);
  final validating = signal(false);
  final validateTotal = signal(0);
  final validateDone = signal(0);

  void createSource(BuildContext context) {
    SourceFormRoute().push(context);
  }

  void editSource(BuildContext context, SourceEntity source) async {
    SourceFormRoute(source: source).push(context);
  }

  void exportSources(BuildContext context) => _exportSource(context);
  void importLocalSource(BuildContext context) => _importLocalSource(context);

  void importNetworkSource(BuildContext context) =>
      _importNetworkSource(context);

  Future<void> initSignals() async {
    sources.value = await SourceService().getAllSources();
    sources.value.sort((a, b) {
      final weightA = a.enabled ? -9999 : 9999;
      final weightB = b.enabled ? -9999 : 9999;
      return weightA.compareTo(weightB);
    });
  }

  void openSourceBottomSheet(BuildContext context) async {
    var sourceBottomSheet = SourceBottomSheet(
      onImportNetworkSource: () => _importNetworkSource(context),
      onImportLocalSource: () => _importLocalSource(context),
      onExportSource: () => _exportSource(context),
      onValidateSources: () => _validateSources(context),
    );
    showModalBottomSheet(
      showDragHandle: true,
      builder: (_) => sourceBottomSheet,
      context: context,
    );
  }

  void validateSources(BuildContext context) => _validateSources(context);

  void _exportSource(BuildContext context) async {
    Navigator.of(context).pop();
    final json = SourceCodec.encode(sources.value);
    final directory = await getApplicationDocumentsDirectory();
    final filePath = join(directory.path, 'sources.json');
    await File(filePath).writeAsString(jsonEncode(json));
    if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
      final bytes = await File(filePath).readAsBytes();
      final output = await FilePicker.platform.saveFile(
        dialogTitle: '导出书源',
        fileName: 'sources.json',
      );
      if (output == null) return;
      File(output).writeAsBytes(bytes);
    } else {
      Share.shareXFiles([XFile(filePath)], subject: 'sources.json');
    }
  }

  void _getSourceContent(
    BuildContext context,
    String value, {
    String from = 'local',
  }) async {
    final router = Navigator.of(context);
    if (from == 'network') {
      router.pop();
    }
    showDialog(
      barrierDismissible: false,
      builder: (context) => SourceImportLoadingDialog(),
      context: context,
    );

    try {
      final timeout = Duration(milliseconds: 30000);
      List<SourceEntity> sources = [];
      if (from == 'network') {
        sources = await Parser.importNetworkSource(value, timeout);
      } else {
        sources = SourceCodec.decode(value);
      }
      List<SourceEntity> newSources = [];
      List<SourceEntity> oldSources = [];
      for (var source in sources) {
        var index = this.sources.value.indexWhere((element) {
          return SourceCodec.isSameSource(element, source);
        });
        if (index != -1) {
          oldSources.add(source.copyWith(id: this.sources.value[index].id));
        } else {
          newSources.add(source);
        }
      }
      this.newSources.value = newSources;
      this.oldSources.value = oldSources;
      if (!context.mounted) return;
      router.pop();
      if (oldSources.isNotEmpty) {
        var sourceImportAlertDialog = SourceImportAlertDialog(
          message: StringConfig.foundSameSource.format([oldSources.length]),
          onConfirm: (override) async {
            final router = Navigator.of(context);
            await _importSources(override);
            router.pop();
          },
        );
        if (!context.mounted) return;
        showDialog(builder: (_) => sourceImportAlertDialog, context: context);
      } else {
        await _importSources(false);
      }
    } catch (error) {
      if (!context.mounted) return;
      router.pop();
      DialogUtil.snackBar(error.toString());
    }
  }

  void _importLocalSource(BuildContext context) async {
    Navigator.of(context).pop();
    final result = await FilePicker.platform.pickFiles();
    if (result != null) {
      DialogUtil.openDialog(
        SourceImportLoadingDialog(),
        barrierDismissible: false,
      );
      try {
        final file = File(result.files.single.path!);
        final content = await file.readAsString();
        _parseContent(content);
        DialogUtil.dismiss();
        if (oldSources.value.isNotEmpty) {
          DialogUtil.openDialog(
            SourceImportAlertDialog(
              message: StringConfig.foundSameSource.format([
                oldSources.value.length,
              ]),
              onConfirm: (override) async {
                DialogUtil.dismiss();
                await _importSources(override);
              },
            ),
            barrierDismissible: false,
          );
        } else {
          await _importSources(false);
        }
      } catch (error) {
        DialogUtil.dismiss();
        DialogUtil.snackBar(error.toString());
      }
    }
  }

  void _importNetworkSource(BuildContext context) async {
    Navigator.of(context).pop();
    var sourceImportBottomSheet = SourceImportBottomSheet(
      onConfirm: (value) => _getSourceContent(context, value, from: 'network'),
    );
    showModalBottomSheet(
      showDragHandle: true,
      builder: (_) => sourceImportBottomSheet,
      context: context,
    );
    // router.pop();
  }

  Future<void> _importSources(bool override) async {
    var service = SourceService();
    if (override) {
      for (var oldSource in oldSources.value) {
        await service.updateSource(oldSource);
      }
    }
    if (newSources.value.isNotEmpty) {
      await service.addSources(newSources.value);
    }
    initSignals();
  }

  void _parseContent(String content) {
    final parsedSources = SourceCodec.decode(content);
    List<SourceEntity> newSources = [];
    List<SourceEntity> updatedSources = [];
    for (var source in parsedSources) {
      var index = sources.value.indexWhere((item) {
        return SourceCodec.isSameSource(item, source);
      });
      if (index != -1) {
        updatedSources.add(source.copyWith(id: sources.value[index].id));
      } else {
        newSources.add(source);
      }
    }
    this.newSources.value = [...newSources];
    oldSources.value = [...updatedSources];
  }

  Future<Stream<int>> _validate() async {
    final controller = StreamController<int>();
    var service = SourceService();
    for (var source in sources.value) {
      await service.updateSource(source.copyWith(enabled: false));
    }
    final duration = Duration(seconds: 1200);
    final timeout = Duration(milliseconds: 30000);
    final stream = await Parser.validate('都市', 16, duration, timeout);
    List<int> valid = [];
    stream.listen(
      (id) {
        if (valid.contains(id)) return;
        valid.add(id);
        controller.add(id);
        final source = sources.value.where((element) => element.id == id).first;
        service.updateSource(source.copyWith(enabled: true));
      },
      onDone: () => controller.close(),
      onError: (_) => controller.close(),
    );
    return controller.stream;
  }

  void _validateSources(BuildContext context) async {
    if (validating.value) return;
    validating.value = true;
    validateTotal.value = sources.value.length;
    validateDone.value = 0;
    try {
      final stream = await _validate();
      stream.listen(
        (event) {
          validateDone.value = (validateDone.value + 1).clamp(
            0,
            validateTotal.value,
          );
        },
        onDone: () {
          validating.value = false;
          initSignals();
        },
        onError: (_) {
          validating.value = false;
        },
      );
    } catch (error) {
      validating.value = false;
      DialogUtil.snackBar('校验失败：$error');
    }
  }
}
