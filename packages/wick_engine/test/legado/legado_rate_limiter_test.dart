import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wick_engine/legado/legado_source_engine.dart';
import 'package:wick_engine/legado/model/book_source.dart';
import 'package:wick_engine/legado/net/analyze_url.dart';
import 'package:wick_engine/legado/net/legado_http_client.dart';
import 'package:wick_engine/legado/net/legado_rate_limiter.dart';

void main() {
  group('concurrentRate 解析', () {
    test('支持次数/毫秒、逗号分隔与单数字格式', () {
      final a = parseLegadoConcurrentRate('1/1500');
      expect(a?.permits, 1);
      expect(a?.window, const Duration(milliseconds: 1500));

      final b = parseLegadoConcurrentRate('3/1000');
      expect(b?.permits, 3);
      expect(b?.window, const Duration(milliseconds: 1000));

      final c = parseLegadoConcurrentRate('1,3000');
      expect(c?.permits, 1);
      expect(c?.window, const Duration(milliseconds: 3000));

      final d = parseLegadoConcurrentRate('1000');
      expect(d?.permits, 1);
      expect(d?.window, const Duration(milliseconds: 1000));

      final e = parseLegadoConcurrentRate('3/1');
      expect(e?.permits, 3);
      expect(e?.window, const Duration(milliseconds: 1));
    });

    test('空值、0 与非法格式关闭限流', () {
      for (final value in [
        '',
        '  ',
        '0',
        '0/0',
        '1/0',
        '0/1000',
        'abc',
        '1/2/3',
      ]) {
        expect(parseLegadoConcurrentRate(value), isNull, reason: value);
      }
    });
  });

  group('LegadoRequestRateLimiter 滑动窗口', () {
    test('同一 key 超过次数后在窗口释放前等待', () async {
      var now = DateTime(2026, 1, 1);
      final waits = <int>[];
      final limiter = LegadoRequestRateLimiter(
        now: () => now,
        delay: (duration) async {
          waits.add(duration.inMilliseconds);
          now = now.add(duration);
        },
      );
      final futures = <Future<void>>[];
      for (var i = 0; i < 7; i++) {
        futures.add(limiter.acquire('https://a.example', '3/1000'));
      }
      await Future.wait(futures);
      expect(waits, [1000, 1000]);
    });

    test('不同书源 key 互不影响且无需等待', () async {
      var now = DateTime(2026, 1, 1);
      final waits = <int>[];
      final limiter = LegadoRequestRateLimiter(
        now: () => now,
        delay: (duration) async {
          waits.add(duration.inMilliseconds);
          now = now.add(duration);
        },
      );
      await limiter.acquire('source-a', '1/1000');
      await limiter.acquire('source-b', '1/1000');
      expect(waits, isEmpty);
    });

    test('无配置请求直接放行且 reset 可清空窗口', () async {
      var now = DateTime(2026, 1, 1);
      final waits = <int>[];
      final limiter = LegadoRequestRateLimiter(
        now: () => now,
        delay: (duration) async {
          waits.add(duration.inMilliseconds);
          now = now.add(duration);
        },
      );
      await limiter.acquire('source-a', '');
      await limiter.acquire('source-a', 'invalid');
      expect(waits, isEmpty);
      await limiter.acquire('source-a', '1/1000');
      limiter.reset();
      await limiter.acquire('source-a', '1/1000');
      expect(waits, isEmpty);
    });
  });

  group('请求层接入 concurrentRate', () {
    test('书源 limiting 配置传递到 AnalyzeUrl 并在 HTTP 客户端生效', () async {
      final source = LegadoBookSource(
        bookSourceUrl: 'https://rate.example',
        concurrentRate: '1/1000',
      );
      final engine = LegadoSourceEngine.instance;
      final request = engine.buildRequest(source, '/path');
      expect(request.concurrentRate, '1/1000');
      expect(request.sourceKey, 'https://rate.example');

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((req) async {
        req.response.write('ok');
        await req.response.close();
      });
      final base = 'http://${server.address.address}:${server.port}';
      var now = DateTime(2026, 1, 1);
      final waits = <int>[];
      final limiter = LegadoRequestRateLimiter(
        now: () => now,
        delay: (duration) async {
          waits.add(duration.inMilliseconds);
          now = now.add(duration);
        },
      );
      final client = LegadoHttpClient(
        rateLimiter: limiter,
        cacheDuration: Duration.zero,
      );
      await client.request(
        AnalyzeUrl(
          '$base/a',
          sourceKey: source.bookSourceUrl,
          concurrentRate: '1/1000',
        ),
      );
      await client.request(
        AnalyzeUrl(
          '$base/b',
          sourceKey: source.bookSourceUrl,
          concurrentRate: '1/1000',
        ),
      );
      expect(waits, [1000]);
    });
  });
}
