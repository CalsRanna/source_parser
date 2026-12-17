import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class VolumeUtil {
  static const _channel = EventChannel('xyz.cals.source_parser/volume');

  static Stream<String>? _stream;

  static Stream<String> get stream {
    _stream ??= _listen();
    return _stream!;
  }

  static Stream<String> _listen() {
    // 音量键事件通道目前仅由 Android 原生侧实现。
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const Stream<String>.empty();
    }
    return _channel.receiveBroadcastStream().cast<String>();
  }
}
