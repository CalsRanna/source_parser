import 'dart:ffi';
import 'dart:io';

final Map<int, int> _deadlines = <int, int>{};

final Set<int> _expired = <int>{};

final Pointer<NativeFunction<_InterruptHandlerNative>> _interruptCallback =
    Pointer.fromFunction<_InterruptHandlerNative>(_onQuickJsInterrupt, 0);

final Pointer<Void> _nullOpaque = Pointer<Void>.fromAddress(0);
final _SetInterruptHandlerDart? _setInterruptHandler =
    _lookupSetInterruptHandler();

_SetInterruptHandlerDart? _lookupSetInterruptHandler() {
  final library = _openQuickJsLibrary();
  if (library == null) return null;
  try {
    return library
        .lookupFunction<_SetInterruptHandlerNative, _SetInterruptHandlerDart>(
          'JS_SetInterruptHandler',
        );
  } catch (_) {
    return null;
  }
}

int _onQuickJsInterrupt(Pointer<Void> runtime, Pointer<Void> opaque) {
  final deadline = _deadlines[runtime.address];
  if (deadline == null) return 0;
  if (DateTime.now().microsecondsSinceEpoch >= deadline) {
    _expired.add(runtime.address);
    return 1;
  }
  return 0;
}

DynamicLibrary? _openQuickJsLibrary() {
  try {
    if (Platform.environment['FLUTTER_TEST'] == 'true') {
      final override = Platform.environment['LIBQUICKJSC_TEST_PATH'];
      if (override != null && override.isNotEmpty) {
        return DynamicLibrary.open(override);
      }
      final libName = Platform.isWindows
          ? 'quickjs_c_bridge_plugin.dll'
          : Platform.isMacOS
          ? 'libquickjs_c_bridge_plugin.dylib'
          : 'libquickjs_c_bridge_plugin.so';
      final candidates = <String>[
        'packages/quickjs_engine/native/build/$libName',
        '../packages/quickjs_engine/native/build/$libName',
        'native/build/$libName',
      ];
      for (final candidate in candidates) {
        final file = File(candidate);
        if (file.existsSync()) {
          return DynamicLibrary.open(file.absolute.path);
        }
      }
      return DynamicLibrary.open(libName);
    }
    if (Platform.isWindows) {
      return DynamicLibrary.open('quickjs_c_bridge_plugin.dll');
    }
    if (Platform.isLinux) {
      return DynamicLibrary.open(
        Platform.environment['LIBQUICKJSC_PATH'] ??
            'libquickjs_c_bridge_plugin.so',
      );
    }
    if (Platform.isAndroid) {
      return DynamicLibrary.open('libquickjs_c_bridge_plugin.so');
    }
    return DynamicLibrary.process();
  } catch (_) {
    return null;
  }
}

typedef _InterruptHandlerNative =
    Int32 Function(Pointer<Void> runtime, Pointer<Void> opaque);

typedef _SetInterruptHandlerDart =
    void Function(
      Pointer<Void> runtime,
      Pointer<NativeFunction<_InterruptHandlerNative>> handler,
      Pointer<Void> opaque,
    );

typedef _SetInterruptHandlerNative =
    Void Function(
      Pointer<Void> runtime,
      Pointer<NativeFunction<_InterruptHandlerNative>> handler,
      Pointer<Void> opaque,
    );

/// 为 QuickJS 运行时接入原生中断处理器，实现脚本执行超时保护。
class QuickJsInterruptGuard {
  /// 是否成功加载了原生中断函数。
  static bool get isSupported => _setInterruptHandler != null;

  QuickJsInterruptGuard._();

  /// 开始一次带超时的求值；[timeout] 为空或非正数表示不限制。
  static void begin(Pointer<Void> runtime, Duration? timeout) {
    final address = runtime.address;
    _expired.remove(address);
    if (timeout == null || timeout <= Duration.zero) {
      _deadlines.remove(address);
      return;
    }
    _deadlines[address] =
        DateTime.now().microsecondsSinceEpoch + timeout.inMicroseconds;
  }

  /// 结束求值并清理超时状态。
  static void end(Pointer<Void> runtime) {
    final address = runtime.address;
    _deadlines.remove(address);
    _expired.remove(address);
  }

  /// 当前运行时本次求值是否已经触发超时中断。
  static bool hasTimedOut(Pointer<Void> runtime) {
    return _expired.contains(runtime.address);
  }

  /// 在当前运行时上注册中断回调（可在运行时创建后调用一次）。
  static void install(Pointer<Void> runtime) {
    final setter = _setInterruptHandler;
    if (setter == null) return;
    try {
      setter(runtime, _interruptCallback, _nullOpaque);
    } catch (_) {
      // 原生库缺少符号时忽略，退化为无超时保护。
    }
  }
}
