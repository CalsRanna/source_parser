import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';

class SourceImportBottomSheet extends StatefulWidget {
  final void Function(String)? onConfirm;
  const SourceImportBottomSheet({super.key, this.onConfirm});

  @override
  State<SourceImportBottomSheet> createState() =>
      _SourceImportBottomSheetState();
}

class _SourceImportBottomSheetState extends State<SourceImportBottomSheet> {
  final controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = controller.text.trim();
    if (value.isEmpty) return;
    widget.onConfirm?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.paddingOf(context).bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(
                '网络导入书源',
                style: context.m3eText.titleLargeEmphasized.copyWith(
                  color: colors.onSurface,
                ),
              ),
            ),
            TextField(
              controller: controller,
              autofocus: true,
              textInputAction: TextInputAction.go,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                hintText: 'https://raw.githubusercontent.com/.../sources.json',
                prefixIcon: Icon(HugeIcons.strokeRoundedLink01, size: 20),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '目前仅支持 GitHub 仓库中文件的原始地址。',
              style: context.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            M3EExpressiveButton(
              label: '开始导入',
              icon: HugeIcons.strokeRoundedCloudDownload,
              expanded: true,
              large: true,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
