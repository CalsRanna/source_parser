import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/design/design.dart';
import 'package:wick/util/dialog_util.dart';

class AvailableSourceBottomSheet extends StatelessWidget {
  final void Function()? onDestroy;
  const AvailableSourceBottomSheet({super.key, this.onDestroy});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: M3ESegmentedListSection(
          padding: EdgeInsets.zero,
          children: [
            M3ESegmentedListTile(
              leading: const M3ESegmentedLead(
                icon: HugeIcons.strokeRoundedArrowDataTransferHorizontal,
              ),
              titleText: StringConfig.change,
              onTap: DialogUtil.dismiss,
            ),
            M3ESegmentedListTile(
              leading: const M3ESegmentedLead(
                icon: HugeIcons.strokeRoundedEdit02,
              ),
              titleText: StringConfig.edit,
              onTap: DialogUtil.dismiss,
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
              onTap: () => openDestroyDialog(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> openDestroyDialog(BuildContext context) async {
    DialogUtil.dismiss();
    final result = await DialogUtil.confirm(
      StringConfig.destroyAvailableSource,
      destructive: true,
    );
    if (result == null || !result) return;
    onDestroy?.call();
  }
}
