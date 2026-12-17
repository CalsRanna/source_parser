import 'package:flutter/material.dart';
import 'package:signals/signals.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/database/service.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/util/dialog_util.dart';
import 'package:wick/util/shared_preference_util.dart';

class DeveloperViewModel {
  final enableDeveloperMode = signal(true);

  Future<void> cleanDatabase(BuildContext context) async {
    var laconic = DatabaseService.instance.laconic;
    await laconic.table('book_sources').where('id', 0).delete();
    await laconic.table('books').where('id', 0).delete();
    // await laconic.table('books').where('source_id', 0).delete();
    await laconic.table('chapters').where('id', 0).delete();
    await laconic.table('chapters').where('book_id', 0).delete();
    await laconic.table('covers').where('id', 0).delete();
    await laconic.table('covers').where('book_id', 0).delete();
    await laconic.table('available_sources').where('id', 0).delete();
    await laconic.table('available_sources').where('book_id', 0).delete();
    await laconic.table('available_sources').where('source_id', 0).delete();
    if (!context.mounted) return;
    DialogUtil.snackBar(StringConfig.databaseCleaned);
  }

  void disableDeveloperMode(BuildContext context) {
    enableDeveloperMode.value = false;
    SharedPreferenceUtil.setDeveloperMode(false);
    Navigator.of(context).pop(false);
  }

  void navigateColor(BuildContext context) {
    ReaderThemeEditorColorPickerRoute().push(context);
  }

  void navigateDatabasePage(BuildContext context) {
    DatabaseRoute().push(context);
  }

  void navigateFileManagerPage(BuildContext context) {
    FileManagerRoute().push(context);
  }
}
