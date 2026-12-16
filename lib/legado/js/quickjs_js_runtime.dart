import 'dart:convert';

import 'package:quickjs_engine/quickjs_engine.dart';

import 'package:source_parser/legado/js/legado_js_host.dart';
import 'package:source_parser/legado/rule/js_runtime.dart';

/// 基于 QuickJS-NG（`quickjs_engine`）的 Legado JS 运行时。
///
/// - 同步执行脚本，通过注入宿主函数把 `java.*`、`cache`、`cookie`、
///   `source`、`book`、`chapter` 调用转发给 [LegadoJsHost]；
/// - 遇到 `java.ajax` 等网络调用且响应尚不在记忆表时抛出
///   [LegadoJsSuspendException]，由 [runWithReplay] / [evaluateAsync] 异步
///   补齐响应后重放脚本；
/// - 当原生库不可用（例如未配置 `LIBQUICKJSC_TEST_PATH` 的单元测试环境）且
///   提供了 [fallback] 时，自动回退到回退运行时。
class LegadoQuickJsRuntime
    implements
        LegadoAsyncJsRuntime,
        LegadoJsRuleBindable,
        LegadoJsReplayMemo,
        LegadoJsLibraryBindable {
  LegadoQuickJsRuntime({
    LegadoJsHost? host,
    this.resolver,
    this.fallback,
    this.maxReplay = 8,
  }) : host = host ?? LegadoJsHost();

  final LegadoJsHost host;
  final LegadoJsRequestResolver? resolver;
  final LegadoJsRuntime? fallback;
  final int maxReplay;

  JavascriptRuntime? _engine;
  JSInvokable? _setGlobal;
  JSInvokable? _bindObject;
  Object? _engineError;
  bool _engineFailed = false;
  final Set<String> _boundKeys = {};
  final List<LegadoJsRuleBridge> _ruleStack = [];

  bool get isEngineAvailable => _engine != null && !_engineFailed;

  @override
  void pushRule(LegadoJsRuleBridge bridge) {
    _ruleStack.add(bridge);
    host.ruleBridge = bridge;
  }

  @override
  void popRule() {
    if (_ruleStack.isNotEmpty) _ruleStack.removeLast();
    host.ruleBridge = _ruleStack.isEmpty ? null : _ruleStack.last;
  }

  JavascriptRuntime? _ensureRuntime() {
    if (_engine != null) return _engine;
    if (_engineFailed) return null;
    try {
      final runtime = getJavascriptRuntime(xhr: false);
      final setGlobal = runtime
          .evaluate('(k, v) => { globalThis[k] = v; return true; }')
          .rawResult as JSInvokable;
      setGlobal.invoke([
        '__legado_host_call__',
        (String name, dynamic args) {
          final list = args is List
              ? args
              : (args == null ? <Object?>[] : <Object?>[args]);
          return host.call(name, list);
        },
      ]);
      final init = runtime.evaluate(_preamble);
      if (init.isError) {
        throw LegadoJsException('初始化 JS 运行环境失败: ${init.stringResult}');
      }
      final bindObject =
          runtime.evaluate('globalThis.__legado_bind_object__').rawResult;
      if (bindObject is! JSInvokable) {
        throw LegadoJsException('初始化 JS 运行环境失败: 无法获取绑定函数');
      }
      _engine = runtime;
      _setGlobal = setGlobal;
      _bindObject = bindObject;
      return runtime;
    } catch (error) {
      _engineError = error;
      _engineFailed = true;
      if (fallback == null) rethrow;
      return null;
    }
  }

  @override
  Object? evaluate(String script, Map<String, Object?> bindings) {
    final runtime = _ensureRuntime();
    if (runtime == null) {
      final fallbackRuntime = fallback;
      if (fallbackRuntime == null) {
        throw LegadoJsException('QuickJS 运行时不可用: $_engineError');
      }
      return fallbackRuntime.evaluate(script, bindings);
    }
    _resetStaleBindings(bindings);
    final pushedScopes = <String>[];
    try {
      for (final kind in const ['source', 'book', 'chapter']) {
        final value = bindings[kind];
        if (value is Map) {
          final map = _asScopeMap(value);
          host.pushScope(kind, map);
          pushedScopes.add(kind);
          _bindObject!.invoke([kind, _jsSafe(map)]);
        } else {
          _bindObject!.invoke([kind, <String, Object?>{}]);
        }
      }
      for (final entry in bindings.entries) {
        final key = entry.key;
        if (key == 'source' || key == 'book' || key == 'chapter') continue;
        _setGlobal!.invoke([key, _jsSafe(entry.value)]);
        _boundKeys.add(key);
      }
      final result = runtime.evaluate(script);
      if (result.isError) {
        throw _convertError(result);
      }
      return result.rawResult;
    } finally {
      for (final kind in pushedScopes) {
        host.popScope(kind);
      }
    }
  }

  void _resetStaleBindings(Map<String, Object?> bindings) {
    final stale =
        _boundKeys.where((key) => !bindings.containsKey(key)).toList();
    for (final key in stale) {
      _setGlobal!.invoke([key, null]);
      _boundKeys.remove(key);
    }
  }

  Object _convertError(JsEvalResult result) {
    final raw = result.rawResult;
    final message = raw is JSError ? raw.message : result.stringResult;
    const suspendMarker = '__LEGADO_SUSPEND__';
    final suspendIndex = message.indexOf(suspendMarker);
    if (suspendIndex >= 0) {
      var payload = message.substring(suspendIndex + suspendMarker.length);
      final newline = payload.indexOf('\n');
      if (newline >= 0) payload = payload.substring(0, newline);
      try {
        final decoded = jsonDecode(payload);
        if (decoded is List) {
          final requests = decoded
              .map(LegadoJsPendingRequest.fromJson)
              .whereType<LegadoJsPendingRequest>()
              .toList();
          if (requests.isNotEmpty) {
            return LegadoJsSuspendException(requests);
          }
        }
      } catch (_) {
        // 解析失败时按普通 JS 错误处理。
      }
      return LegadoJsException(message);
    }
    const unsupportedMarker = '__LEGADO_UNSUPPORTED__';
    final unsupportedIndex = message.indexOf(unsupportedMarker);
    if (unsupportedIndex >= 0) {
      return LegadoJsUnsupportedException(
        message.substring(unsupportedIndex + unsupportedMarker.length).trim(),
      );
    }
    return LegadoJsException(message);
  }

  final Set<String> _loadedLibraries = {};

  @override
  void ensureJsLibrary(String script, Map<String, Object?> bindings) {
    final trimmed = script.trim();
    if (trimmed.isEmpty || _loadedLibraries.contains(trimmed)) return;
    _loadedLibraries.add(trimmed);
    try {
      evaluate(trimmed, bindings);
    } catch (_) {
      _loadedLibraries.remove(trimmed);
      rethrow;
    }
  }

  @override
  Map<String, Object?>? readReplayMemo(String id) => host.getMemo(id);

  @override
  Never suspendForReplay(LegadoJsPendingRequest request) {
    throw LegadoJsSuspendException([request]);
  }

  @override
  Future<Object?> evaluateAsync(
    String script,
    Map<String, Object?> bindings,
  ) {
    return runWithReplay(() => evaluate(script, bindings));
  }

  @override
  Future<T> runWithReplay<T>(T Function() action) async {
    final requestResolver = resolver;
    if (requestResolver == null) return action();
    host.clearMemo();
    try {
      for (var attempt = 0; attempt <= maxReplay; attempt++) {
        try {
          return action();
        } on LegadoJsSuspendException catch (e) {
          var resolvedAny = false;
          for (final request in e.requests) {
            if (host.hasMemo(request.id)) continue;
            final data = await requestResolver(request, host);
            host.putMemo(request.id, data);
            resolvedAny = true;
          }
          if (!resolvedAny) rethrow;
        }
      }
      throw const LegadoJsException('JS 脚本网络请求重放次数超过上限');
    } finally {
      host.clearMemo();
    }
  }

  void dispose() {
    final engine = _engine;
    _engine = null;
    _setGlobal = null;
    _bindObject = null;
    _boundKeys.clear();
    _ruleStack.clear();
    host.ruleBridge = null;
    if (engine != null) {
      try {
        engine.dispose();
      } catch (_) {
        // 释放失败忽略。
      }
    }
  }

  static Map<String, Object?> _asScopeMap(Map<dynamic, dynamic> value) {
    if (value is Map<String, Object?>) return value;
    try {
      return value.cast<String, Object?>();
    } catch (_) {
      return _toStringKeyedMap(value);
    }
  }

  static Map<String, Object?> _toStringKeyedMap(Map<dynamic, dynamic> value) {
    final result = <String, Object?>{};
    value.forEach((key, item) {
      result[key.toString()] = item is Map
          ? _toStringKeyedMap(item)
          : item is List
              ? item.map(_jsSafe).toList()
              : item;
    });
    return result;
  }

  static Object? _jsSafe(Object? value) {
    if (value == null || value is bool || value is num || value is String) {
      return value;
    }
    if (value is List) return value.map(_jsSafe).toList();
    if (value is Map) {
      return value.map((key, item) => MapEntry(key.toString(), _jsSafe(item)));
    }
    return value.toString();
  }

  static const String _preamble = r'''
(function () {
  const hostCall = globalThis.__legado_host_call__;
  function __suspend(requests) {
    throw new Error('__LEGADO_SUSPEND__' + JSON.stringify(requests));
  }
  function __call(name, args) {
    const env = hostCall(name, args || []);
    if (env && env.suspend) __suspend(env.suspend);
    if (env && env.unsupported) {
      throw new Error('__LEGADO_UNSUPPORTED__' + env.unsupported);
    }
    if (env && env.error) throw new Error(env.error);
    if (!env) return undefined;
    return env.value;
  }
  function __wrapResponse(data) {
    if (!data) return null;
    const headers = data.headers || {};
    function header(name) {
      const lower = String(name).toLowerCase();
      for (const key in headers) {
        if (key.toLowerCase() === lower) {
          const value = headers[key];
          if (Array.isArray(value)) return value.length ? String(value[0]) : '';
          if (value == null) return null;
          return String(value);
        }
      }
      return null;
    }
    return {
      body: function () { return data.body == null ? '' : String(data.body); },
      statusCode: function () { return data.statusCode || 0; },
      code: function () { return data.statusCode || 0; },
      message: function () { return data.message || ''; },
      statusMessage: function () { return data.message || ''; },
      url: function () { return data.url || ''; },
      header: header,
      headers: function () { return headers; },
      cookies: function () { return data.cookies || {}; },
      callTime: function () { return data.callTimeMs || 0; },
      isSuccessful: function () {
        const code = data.statusCode || 0;
        return code >= 200 && code < 300;
      },
      raw: function () { return {}; },
      errorBody: function () { return null; },
      toString: function () { return data.body == null ? '' : String(data.body); }
    };
  }
  function __makeSymmetricCrypto(transformation, key, iv) {
    let currentIv = iv;
    const cipher = {
      setIv: function (value) { currentIv = value; return cipher; },
      encrypt: function (data) {
        return __call('java.symmetric', ['encrypt', transformation, key, currentIv, data]);
      },
      encryptBase64: function (data) {
        return __call('java.symmetric', ['encryptBase64', transformation, key, currentIv, data]);
      },
      encryptHex: function (data) {
        return __call('java.symmetric', ['encryptHex', transformation, key, currentIv, data]);
      },
      decrypt: function (data) {
        return __call('java.symmetric', ['decrypt', transformation, key, currentIv, data]);
      },
      decryptStr: function (data) {
        return __call('java.symmetric', ['decryptStr', transformation, key, currentIv, data]);
      }
    };
    return cipher;
  }
  function __methodProxy(prefix, special) {
    return new Proxy({}, {
      get: function (target, prop) {
        if (prop === 'toString' || prop === 'valueOf') {
          return function () { return '[' + prefix + ']'; };
        }
        if (typeof prop === 'symbol') return undefined;
        if (prop === 'then') return undefined;
        if (special && Object.prototype.hasOwnProperty.call(special, prop)) {
          return special[prop];
        }
        return function (...args) {
          return __call(prefix + '.' + String(prop), args);
        };
      }
    });
  }
  globalThis.java = __methodProxy('java', {
    createSymmetricCrypto: __makeSymmetricCrypto,
    ajax: function (...args) { return __call('java.ajax', args); },
    ajaxAll: function (...args) {
      const list = __call('java.ajaxAll', args) || [];
      return list.map(__wrapResponse);
    },
    ajaxTestAll: function (...args) {
      const list = __call('java.ajaxTestAll', args) || [];
      return list.map(__wrapResponse);
    },
    connect: function (...args) { return __wrapResponse(__call('java.connect', args)); },
    get: function (...args) {
      if (args.length >= 2) return __wrapResponse(__call('java.get', args));
      return __call('java.get', args);
    },
    head: function (...args) { return __wrapResponse(__call('java.head', args)); },
    post: function (...args) { return __wrapResponse(__call('java.post', args)); }
  });
  globalThis.cache = __methodProxy('cache');
  globalThis.cookie = __methodProxy('cookie');

  const objectMethods = {
    source: ['getKey', 'getSource', 'getVariable', 'putVariable', 'get', 'put',
      'setVariable', 'getHeaderMap', 'getLoginHeader', 'getLoginHeaderMap',
      'putLoginHeader', 'removeLoginHeader', 'getLoginInfo', 'getLoginInfoMap',
      'putLoginInfo', 'removeLoginInfo', 'hasLogin', 'hasLoginForm',
      'isLoginUiV2', 'refreshExplore', 'refreshJSLib'],
    book: ['getVariable', 'putVariable', 'update'],
    chapter: ['getVariable', 'putVariable', 'putLyric', 'putImgUrl', 'update']
  };
  function __makeObject(kind, data) {
    const target = data || {};
    const methods = objectMethods[kind] || [];
    return new Proxy(target, {
      get: function (obj, prop) {
        if (typeof prop === 'symbol') return obj[prop];
        if (prop === 'toString') return function () { return '[object ' + kind + ']'; };
        if (prop in obj) return obj[prop];
        if (methods.indexOf(prop) >= 0) {
          return function (...args) {
            return __call(kind + '.' + String(prop), args);
          };
        }
        return undefined;
      },
      set: function (obj, prop, value) {
        obj[prop] = value;
        return true;
      }
    });
  }
  globalThis.__legado_bind_object__ = function (kind, data) {
    globalThis[kind] = __makeObject(kind, data || {});
  };
})();
''';
}
