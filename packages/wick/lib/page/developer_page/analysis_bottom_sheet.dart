import 'package:flutter/material.dart';
import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:wick/design/design.dart';

class AnalysisBottomSheet extends StatelessWidget {
  final String content;
  final bool loading;

  const AnalysisBottomSheet({
    super.key,
    required this.content,
    required this.loading,
  });

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const M3ELoadingIndicator(size: 44),
              const SizedBox(height: 16),
              Text(
                'AI 正在分析你的书架…',
                style: context.m3eText.titleMediumEmphasized.copyWith(
                  color: context.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              const SizedBox(
                width: 200,
                height: 8,
                child: M3EWavyProgressIndicator(height: 8),
              ),
            ],
          ),
        ),
      );
    }
    if (content.trim().isEmpty) {
      return const M3EEmptyState(
        title: '暂无分析结果',
        subtitle: '请先在设置中配置 AI 服务后重试。',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        GptMarkdown(content),
        SizedBox(height: MediaQuery.paddingOf(context).bottom),
      ],
    );
  }
}
