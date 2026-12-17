import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/replacement_entity.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/util/dialog_util.dart';

class ReaderReplacementBottomSheet extends StatelessWidget {
  final ReplacementEntity replacement;
  final void Function()? onDelete;

  const ReaderReplacementBottomSheet({
    super.key,
    required this.replacement,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(
                '${replacement.source}  →  ${replacement.target}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.m3eText.titleLargeEmphasized.copyWith(
                  color: colors.onSurface,
                ),
              ),
            ),
            M3ESegmentedListSection(
              padding: EdgeInsets.zero,
              children: [
                M3ESegmentedListTile(
                  leading: const M3ESegmentedLead(
                    icon: HugeIcons.strokeRoundedEdit02,
                  ),
                  titleText: StringConfig.edit,
                  trailing: Icon(
                    HugeIcons.strokeRoundedArrowRight01,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                  onTap: () => navigateForm(context),
                ),
                M3ESegmentedListTile(
                  leading: const M3ESegmentedLead(
                    icon: HugeIcons.strokeRoundedDelete02,
                  ),
                  title: Text(
                    StringConfig.destroy,
                    style: context.m3eText.titleMediumEmphasized.copyWith(
                      color: colors.error,
                    ),
                  ),
                  onTap: () => openDestroyDialog(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void navigateForm(BuildContext context) {
    DialogUtil.dismiss();
    ReaderReplacementFormRoute().push(context);
  }

  Future<void> openDestroyDialog() async {
    DialogUtil.dismiss();
    final result = await DialogUtil.confirm(
      StringConfig.confirmDeleteReplacement,
      destructive: true,
    );
    if (result != true) return;
    onDelete?.call();
  }
}
