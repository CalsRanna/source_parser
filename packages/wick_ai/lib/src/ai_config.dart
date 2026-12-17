/// OpenAI 兼容接口配置。
class AiConfig {
  final String apiKey;

  final String baseUrl;
  final String model;
  const AiConfig({
    required this.apiKey,
    required this.baseUrl,
    required this.model,
  });

  bool get isConfigured => apiKey.isNotEmpty && baseUrl.isNotEmpty;
}
