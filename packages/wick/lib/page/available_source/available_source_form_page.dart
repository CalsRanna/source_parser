import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';

@RoutePage()
class AvailableSourceFormPage extends StatefulWidget {
  const AvailableSourceFormPage({super.key});

  @override
  State<AvailableSourceFormPage> createState() =>
      _AvailableSourceFormPageState();
}

class _AvailableSourceFormPageState extends State<AvailableSourceFormPage> {
  final controller = TextEditingController();
  final focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    focusNode.requestFocus();
  }

  @override
  void dispose() {
    controller.dispose();
    focusNode.dispose();
    super.dispose();
  }

  void handlePressed() {
    Navigator.of(context).pop(controller.text);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: const Text('书源地址'),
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
                  '请输入可解析的地址，通常用于搜索功能不可用的书源。',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: SingleChildScrollView(
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      maxLines: null,
                      minLines: 8,
                      textInputAction: TextInputAction.newline,
                      decoration: const InputDecoration(
                        hintText: 'https://example.com/search?q={{key}}',
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                M3EExpressiveButton(
                  label: '保存地址',
                  icon: HugeIcons.strokeRoundedTick02,
                  expanded: true,
                  large: true,
                  onPressed: handlePressed,
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
