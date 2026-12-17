import 'package:openai_dart/openai_dart.dart';

import 'ai_config.dart';

/// 对 OpenAI 兼容 Chat Completions 接口的轻量封装。
class WickAi {
  final AiConfig config;

  final OpenAIClient _client;
  WickAi(this.config, {OpenAIClient? client})
    : _client =
          client ??
          OpenAIClient(apiKey: config.apiKey, baseUrl: config.baseUrl);

  /// 用书架等内容替换模板中的 `{content}` 后发起分析。
  Future<String> analyzeBooks({
    required String promptTemplate,
    required String content,
  }) {
    return complete(renderPrompt(promptTemplate, content));
  }

  /// 发送单条用户消息并返回首个候选回复内容。
  Future<String> complete(String prompt) async {
    final request = CreateChatCompletionRequest(
      model: ChatCompletionModel.modelId(config.model),
      messages: [
        ChatCompletionMessage.user(
          content: ChatCompletionUserMessageContent.string(prompt),
        ),
      ],
    );
    final response = await _client.createChatCompletion(request: request);
    return response.choices.first.message.content ?? '';
  }

  /// 将 [content] 填入模板的 `{content}` 占位符。
  static String renderPrompt(String promptTemplate, String content) {
    return promptTemplate.replaceAll('{content}', content);
  }
}
