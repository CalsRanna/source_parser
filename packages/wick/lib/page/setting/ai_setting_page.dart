import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';
import 'package:wick/util/shared_preference_util.dart';

@RoutePage()
class AiSettingPage extends StatefulWidget {
  const AiSettingPage({super.key});

  @override
  State<AiSettingPage> createState() => _AiSettingPageState();
}

class _AiSettingPageState extends State<AiSettingPage> {
  final baseUrlController = TextEditingController();
  final apiKeyController = TextEditingController();
  final modelController = TextEditingController();
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(scrolledUnderElevation: 0, title: const Text('AI 设置')),
      body: M3EResponsiveContent(
        child: ListView(
          padding: EdgeInsets.all(context.m3eHorizontalPadding),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Icon(
                    HugeIcons.strokeRoundedAiMagic,
                    size: 24,
                    color: context.colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'AI 设置用于「分析书架」功能，请使用 OpenAI 兼容接口。',
                      style: context.textTheme.bodyMedium?.copyWith(
                        color: context.colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: baseUrlController,
              decoration: const InputDecoration(
                labelText: 'Base URL',
                hintText: 'https://openrouter.ai/api/v1',
              ),
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: apiKeyController,
              decoration: const InputDecoration(labelText: 'API Key'),
              obscureText: true,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: modelController,
              decoration: const InputDecoration(
                labelText: 'Model',
                hintText: 'google/gemini-2.5-pro',
              ),
            ),
            const SizedBox(height: 24),
            M3EExpressiveButton(
              label: _saving ? '保存中…' : '保存',
              icon: HugeIcons.strokeRoundedTick02,
              expanded: true,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    baseUrlController.dispose();
    apiKeyController.dispose();
    modelController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    final baseUrl = await SharedPreferenceUtil.getAiBaseUrl();
    final apiKey = await SharedPreferenceUtil.getAiApiKey();
    final model = await SharedPreferenceUtil.getAiModel();
    if (!mounted) return;
    baseUrlController.text = baseUrl;
    apiKeyController.text = apiKey;
    modelController.text = model;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await SharedPreferenceUtil.setAiBaseUrl(baseUrlController.text.trim());
    await SharedPreferenceUtil.setAiApiKey(apiKeyController.text.trim());
    await SharedPreferenceUtil.setAiModel(modelController.text.trim());
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('保存成功'),
      ),
    );
  }
}
