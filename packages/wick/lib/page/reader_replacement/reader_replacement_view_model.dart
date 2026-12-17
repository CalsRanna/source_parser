import 'package:flutter/widgets.dart';
import 'package:signals/signals.dart';
import 'package:wick/database/replacement_service.dart';
import 'package:wick/model/replacement_entity.dart';
import 'package:wick/page/reader_replacement/reader_replacement_bottom_sheet.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/util/dialog_util.dart';

class ReaderReplacementViewModel {
  final replacements = signal<List<ReplacementEntity>>([]);

  Future<void> addReplacement(BuildContext context, int bookId) async {
    var replacement = await ReaderReplacementFormRoute()
        .push<ReplacementEntity>(context);
    if (replacement == null) return;
    var copiedReplacement = replacement.copyWith(bookId: bookId);
    await ReplacementService().addReplacement(copiedReplacement);
    replacements.value = await ReplacementService().getReplacementsByBookId(
      bookId,
    );
  }

  Future<void> deleteReplacement(ReplacementEntity replacement) async {
    await ReplacementService().deleteReplacement(replacement);
    replacements.value = await ReplacementService().getReplacementsByBookId(
      replacement.bookId,
    );
  }

  Future<void> initSignals(int bookId) async {
    replacements.value = await ReplacementService().getReplacementsByBookId(
      bookId,
    );
  }

  void openBottomSheet(BuildContext context, int index) {
    var replacement = replacements.value[index];
    var bottomSheet = ReaderReplacementBottomSheet(
      onDelete: () => deleteReplacement(replacement),
      replacement: replacement,
    );
    DialogUtil.openBottomSheet(bottomSheet);
  }
}
