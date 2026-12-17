import 'package:flutter_test/flutter_test.dart';
import 'package:wick_ai/wick_ai.dart';

void main() {
  test('renderPrompt 替换全部 {content} 占位符', () {
    expect(
      WickAi.renderPrompt('书架：{content}；再次：{content}', '[{"name":"A"}]'),
      '书架：[{"name":"A"}]；再次：[{"name":"A"}]',
    );
  });

  test('AiConfig.isConfigured 需要非空 apiKey', () {
    expect(
      const AiConfig(apiKey: '', baseUrl: 'https://a', model: 'm').isConfigured,
      isFalse,
    );
    expect(
      const AiConfig(
        apiKey: 'k',
        baseUrl: 'https://a',
        model: 'm',
      ).isConfigured,
      isTrue,
    );
  });
}
