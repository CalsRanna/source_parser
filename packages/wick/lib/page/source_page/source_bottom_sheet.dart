import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';
import 'package:wick/util/dialog_util.dart';

class SourceBottomSheet extends StatelessWidget {
  final void Function()? onImportNetworkSource;
  final void Function()? onImportLocalSource;
  final void Function()? onExportSource;
  final void Function()? onValidateSources;

  const SourceBottomSheet({
    super.key,
    this.onImportNetworkSource,
    this.onImportLocalSource,
    this.onExportSource,
    this.onValidateSources,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: M3ESegmentedListSection(
          padding: EdgeInsets.zero,
          children: [
            M3ESegmentedListTile(
              leading: const M3ESegmentedLead(
                icon: HugeIcons.strokeRoundedCloudDownload,
              ),
              titleText: '网络导入',
              subtitleText: '从 GitHub 原始文件地址导入书源',
              onTap: () => _run(onImportNetworkSource),
            ),
            M3ESegmentedListTile(
              leading: const M3ESegmentedLead(
                icon: HugeIcons.strokeRoundedInboxDownload,
              ),
              titleText: '本地导入',
              subtitleText: '选择本地 JSON 书源文件',
              onTap: () => _run(onImportLocalSource),
            ),
            M3ESegmentedListTile(
              leading: const M3ESegmentedLead(
                icon: HugeIcons.strokeRoundedUpload04,
              ),
              titleText: '导出所有书源',
              onTap: () => _run(onExportSource),
            ),
            M3ESegmentedListTile(
              leading: const M3ESegmentedLead(
                icon: HugeIcons.strokeRoundedCheckmarkCircle02,
              ),
              titleText: '校验书源',
              subtitleText: '批量测试可用性并启用有效书源',
              onTap: () => _run(onValidateSources),
            ),
          ],
        ),
      ),
    );
  }

  void _run(VoidCallback? callback) {
    DialogUtil.dismiss();
    callback?.call();
  }
}
