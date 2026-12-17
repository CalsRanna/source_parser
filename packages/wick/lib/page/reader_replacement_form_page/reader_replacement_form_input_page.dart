import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';

@RoutePage()
class ReaderReplacementFormInputPage extends StatefulWidget {
  final String title;
  final String value;
  const ReaderReplacementFormInputPage({
    super.key,
    required this.title,
    required this.value,
  });

  @override
  State<ReaderReplacementFormInputPage> createState() =>
      _ReaderReplacementFormInputPageState();
}

class _ReaderReplacementFormInputPageState
    extends State<ReaderReplacementFormInputPage> {
  final controller = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton.filledTonal(
              tooltip: '确认',
              icon: const Icon(HugeIcons.strokeRoundedTick02, size: 20),
              onPressed: _save,
            ),
          ),
        ],
        title: Text(widget.title),
      ),
      body: SafeArea(
        child: M3EResponsiveContent(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.m3eHorizontalPadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                Text(
                  '请输入要${widget.title == '原文' ? '匹配的原文' : '替换为的内容'}。',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: SingleChildScrollView(
                    child: TextField(
                      controller: controller,
                      autofocus: true,
                      maxLines: null,
                      minLines: 6,
                      decoration: const InputDecoration(hintText: '请输入'),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                M3EExpressiveButton(
                  label: '确认',
                  icon: HugeIcons.strokeRoundedTick02,
                  expanded: true,
                  large: true,
                  onPressed: _save,
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    controller.text = widget.value;
  }

  void _save() {
    Navigator.of(context).pop(controller.text);
  }
}
