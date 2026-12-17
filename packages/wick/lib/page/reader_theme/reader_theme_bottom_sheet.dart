import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/design/design.dart';
import 'package:wick/router/router.gr.dart';
import 'package:wick/schema/theme.dart' as schema;
import 'package:wick/util/dialog_util.dart';
import 'package:wick/util/string_extension.dart';

class ReaderThemeBottomSheet extends StatelessWidget {
  final schema.Theme theme;
  final void Function()? onDelete;
  const ReaderThemeBottomSheet({super.key, required this.theme, this.onDelete});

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
                theme.name,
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
                  onTap: () => navigateReaderThemeEditorPage(context),
                ),
                M3ESegmentedListTile(
                  leading: const M3ESegmentedLead(
                    icon: HugeIcons.strokeRoundedDelete02,
                  ),
                  title: Text(
                    StringConfig.destroyTheme,
                    style: context.m3eText.titleMediumEmphasized.copyWith(
                      color: colors.error,
                    ),
                  ),
                  onTap: () => openDestroyDialog(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void navigateReaderThemeEditorPage(BuildContext context) {
    DialogUtil.dismiss();
    ReaderThemeEditorRoute(theme: theme).push(context);
  }

  Future<void> openDestroyDialog(BuildContext context) async {
    DialogUtil.dismiss();
    final result = await DialogUtil.confirm(
      StringConfig.confirmDeleteTheme.format([theme.name]),
      destructive: true,
    );
    if (result != true) return;
    onDelete?.call();
  }
}
