import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:wick_engine/legado/interaction/legado_interaction_scope.dart';
import 'package:wick_engine/legado/js/legado_android_graphics.dart';
import 'package:wick_engine/legado/js/legado_js_cache.dart';
import 'package:wick_engine/legado/js/legado_js_crypto.dart';
import 'package:wick_engine/legado/js/legado_jsoup.dart';
import 'package:wick_engine/legado/net/analyze_url.dart';
import 'package:wick_engine/legado/net/cookie_store.dart';
import 'package:wick_engine/legado/net/url_utils.dart';
import 'package:wick_engine/legado/rule/analyze_by_json_path.dart';
import 'package:wick_engine/legado/rule/js_runtime.dart';

/// 解析一次挂起请求并返回响应数据（写入响应记忆表）。
///
/// [host] 为当前 JS 宿主，可从中读取 `source` 绑定信息（headers、cookie 开关等）。
typedef LegadoJsRequestResolver =
    Future<Map<String, Object?>> Function(
      LegadoJsPendingRequest request,
      LegadoJsHost host,
    );

/// 宿主向应用层派发的 UI 动作（搜索、打开浏览器、打开发现页、复制文本等）。
typedef LegadoJsUiActionHandler =
    void Function(String action, Map<String, Object?> params);

/// Legado JS 运行时的 Dart 宿主。
///
/// 负责分发脚本中的 `java.*`、`cache`、`cookie`、`source`、`book`、
/// `chapter` 调用，并在 `java.ajax` 等网络调用尚无响应时抛出
/// [LegadoJsPendingRequest] 等待外层重放器补齐响应记忆表。
class LegadoJsHost {
  static const Map<String, Map<String, Object?>> _emptyScope = {
    'source': <String, Object?>{},
    'book': <String, Object?>{},
    'chapter': <String, Object?>{},
  };

  final LegadoCookieStore cookieStore;
  final LegadoJsCache cache;

  /// `java.downloadFile` 等文件 API 的沙箱目录。
  final Directory fileDirectory;

  /// Jsoup DOM 节点注册表与选择器引擎。
  final LegadoJsoupEngine jsoup = LegadoJsoupEngine();

  /// `android.graphics` 位图与绘制引擎。
  final LegadoAndroidGraphics androidGraphics = LegadoAndroidGraphics();
  final void Function(String message)? logger;
  final String? userAgent;

  /// 书源绑定数据被 `source.*` 修改后的回调（用于持久化变量与登录信息）。
  final void Function(Map<String, Object?> data)? onSourceChanged;

  /// 应用层 UI 动作回调（`java.searchBook`、`java.startBrowser` 等）。
  LegadoJsUiActionHandler? uiHandler;

  /// 当前规则分析器（供 `java.getString` 等调用），由运行时压栈/出栈。
  LegadoJsRuleBridge? ruleBridge;

  final Map<String, Map<String, Object?>> _memo = {};
  final Map<String, List<Map<String, Object?>>> _scopeStacks = {
    'source': [],
    'book': [],
    'chapter': [],
  };
  final Map<String, Map<String, Object?>> _lastScopeData = {};
  final Map<String, String> _ruleLocal = {};

  LegadoJsHost({
    LegadoCookieStore? cookieStore,
    LegadoJsCache? cache,
    this.logger,
    this.userAgent,
    this.onSourceChanged,
    this.uiHandler,
    Directory? fileDirectory,
  }) : cookieStore = cookieStore ?? LegadoCookieStore(),
       cache = cache ?? LegadoJsCache(),
       fileDirectory =
           fileDirectory ??
           Directory(p.join(Directory.systemTemp.path, 'legado_js_files'));

  Map<String, Object?> get bookData => _dataOf('book');

  Map<String, Object?> get chapterData => _dataOf('chapter');

  Map<String, Object?> get sourceData => _dataOf('source');

  /// 处理 JS 最后一次宿主调用，返回值会被 quickjs 转换为 JS 对象。
  Map<String, Object?> call(String name, List<Object?> args) {
    try {
      final result = _dispatch(name, args.map(_normalizeJavaArg).toList());
      return {'value': _normalizeHostResult(result)};
    } on _SuspendResult catch (e) {
      return {'suspend': e.requests.map((item) => item.toJson()).toList()};
    } on _UnsupportedError catch (e) {
      return {'unsupported': e.message};
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  void clearMemo() => _memo.clear();

  Map<String, Object?>? getMemo(String id) => _memo[id];

  // ---------------------------------------------------------------------------
  // 响应记忆表
  // ---------------------------------------------------------------------------

  bool hasMemo(String id) => _memo.containsKey(id);

  void popScope(String kind) {
    final stack = _scopeStacks[kind];
    if (stack != null && stack.isNotEmpty) stack.removeLast();
  }

  // ---------------------------------------------------------------------------
  // source / book / chapter 作用域
  // ---------------------------------------------------------------------------

  void pushScope(String kind, Map<String, Object?> data) {
    _scopeStacks[kind]?.add(data);
    _lastScopeData[kind] = data;
  }

  void putMemo(String id, Map<String, Object?> data) {
    _memo[id] = data;
  }

  // ---------------------------------------------------------------------------
  // 调用入口
  // ---------------------------------------------------------------------------

  /// 供网络解析器把下载到的原始字节写入沙箱并返回文件路径。
  String saveDownloadedBytes(
    String rawUrl,
    List<int> bytes, {
    String? options,
  }) {
    final type = _downloadType(rawUrl, options);
    final name = _downloadFileName(rawUrl, type);
    final dir = _filesDirectory();
    final file = File(p.join(dir.path, name));
    file.writeAsBytesSync(bytes, flush: true);
    return file.absolute.path;
  }

  void _applyCookie(String url, String cookie, {required bool replace}) {
    final domain = LegadoUrlUtils.subDomain(url);
    if (cookie.trim().isEmpty) {
      cookieStore.clear(domain);
      return;
    }
    final pairs = _cookieStringToMap(cookie);
    if (replace) {
      final existing = _cookieStringToMap(cookieStore.getCookie(domain));
      existing.addAll(pairs);
      cookieStore.clear(domain);
      existing.forEach((name, value) {
        cookieStore.setCookie(domain, name, value);
      });
    } else {
      pairs.forEach((name, value) {
        cookieStore.setCookie(domain, name, value);
      });
    }
  }

  // ---------------------------------------------------------------------------
  // cache.* / cookie.*
  // ---------------------------------------------------------------------------

  Object? _cacheCall(String method, List<Object?> args) {
    switch (method) {
      case 'put':
        cache.put(_str(args, 0), _arg(args, 1), _arg(args, 2));
        return null;
      case 'get':
        return cache.get(_str(args, 0), _arg(args, 1));
      case 'delete':
        cache.delete(_str(args, 0));
        return null;
      case 'putFile':
        cache.putFile(_str(args, 0), _arg(args, 1), _arg(args, 2));
        return null;
      case 'getFile':
        return cache.getFile(_str(args, 0));
      case 'putMemory':
        cache.putMemory(_str(args, 0), _arg(args, 1));
        return null;
      case 'getFromMemory':
        return cache.getFromMemory(_str(args, 0));
      case 'deleteMemory':
        cache.deleteMemory(_str(args, 0));
        return null;
      default:
        throw _UnsupportedError('cache.$method 暂不支持');
    }
  }

  Object? _cookieCall(String method, List<Object?> args) {
    switch (method) {
      case 'getCookie':
        final url = _str(args, 0);
        return cookieStore.getCookie(LegadoUrlUtils.subDomain(url));
      case 'getKey':
        final url = _str(args, 0);
        final key = _str(args, 1);
        final cookie = cookieStore.getCookie(LegadoUrlUtils.subDomain(url));
        return _cookieStringToMap(cookie)[key] ?? '';
      case 'setCookie':
        _applyCookie(
          _str(args, 0),
          _arg(args, 1)?.toString() ?? '',
          replace: false,
        );
        return null;
      case 'replaceCookie':
        _applyCookie(
          _str(args, 0),
          _arg(args, 1)?.toString() ?? '',
          replace: true,
        );
        return null;
      case 'removeCookie':
        cookieStore.clear(LegadoUrlUtils.subDomain(_str(args, 0)));
        return null;
      case 'cookieToMap':
        return _cookieStringToMap(_str(args, 0));
      case 'mapToCookie':
        final raw = _arg(args, 0);
        if (raw is! Map || raw.isEmpty) return null;
        return raw.entries.map((e) => '${e.key}=${e.value}').join('; ');
      case 'setWebCookie':
        return null;
      default:
        throw _UnsupportedError('cookie.$method 暂不支持');
    }
  }

  Map<String, Object?> _dataOf(String kind) {
    final stack = _scopeStacks[kind];
    if (stack != null && stack.isNotEmpty) return stack.last;
    return _lastScopeData[kind] ??
        _emptyScope[kind] ??
        const <String, Object?>{};
  }

  Object? _dispatch(String name, List<Object?> args) {
    if (name == 'jsoup.connect') {
      return _jsoupConnect(args);
    }
    if (name.startsWith('jsoup.')) {
      return jsoup.call(name.substring(6), args);
    }
    if (name.startsWith('java.')) {
      return _java(name.substring(5), args);
    }
    if (name.startsWith('android.graphics.')) {
      return androidGraphics.call(
        name.substring('android.graphics.'.length),
        args,
      );
    }
    if (name.startsWith('cache.')) {
      return _cacheCall(name.substring(6), args);
    }
    if (name.startsWith('cookie.')) {
      return _cookieCall(name.substring(7), args);
    }
    if (name.startsWith('source.')) {
      return _scopeCall('source', name.substring(7), args);
    }
    if (name.startsWith('book.')) {
      return _scopeCall('book', name.substring(5), args);
    }
    if (name.startsWith('chapter.')) {
      return _scopeCall('chapter', name.substring(8), args);
    }
    throw _UnsupportedError('未知的宿主调用: $name');
  }

  Map<String, String> _effectiveHeaderMap(Map<String, Object?> data) {
    final headers = <String, String>{};
    void merge(Object? raw) {
      _jsonMap(raw).forEach((key, value) {
        if (value != null) headers[key] = value.toString();
      });
    }

    merge(data['header']);
    merge(data['loginHeader']);
    final sourceUrl = data['bookSourceUrl']?.toString() ?? '';
    if (data['enabledCookieJar'] == true && sourceUrl.isNotEmpty) {
      final cookie = cookieStore.getCookie(LegadoUrlUtils.subDomain(sourceUrl));
      if (cookie.isNotEmpty) headers.putIfAbsent('Cookie', () => cookie);
    }
    return headers;
  }

  // ---------------------------------------------------------------------------
  // 文件 API（限定在 fileDirectory 沙箱内）
  // ---------------------------------------------------------------------------

  Directory _filesDirectory() {
    if (!fileDirectory.existsSync()) {
      fileDirectory.createSync(recursive: true);
    }
    return fileDirectory;
  }

  // ---------------------------------------------------------------------------
  // java.*
  // ---------------------------------------------------------------------------

  Object? _java(String method, List<Object?> args) {
    switch (method) {
      case 'ajax':
        return _javaAjax(args);
      case 'ajaxAll':
        return _javaAjaxAll(args);
      case 'ajaxTestAll':
        return _javaAjaxTestAll(args);
      case 'connect':
      case 'head':
        return _javaRequest(method, args);
      case 'post':
        return _javaRequest('post', args);
      case 'get':
        if (args.length >= 2) return _javaRequest('get', args);
        if (ruleBridge != null) return ruleBridge!.get(_str(args, 0));
        return _ruleLocal[_str(args, 0)] ?? '';
      case 'downloadFile':
        return _javaDownloadFile(args);
      case 'readFile':
        return _javaReadFile(args);
      case 'writeFile':
        return _javaWriteFile(args);
      case 'deleteFile':
        return _javaDeleteFile(args);
      case 'importScript':
        return _javaImportScript(args);
      case 'base64EncodeBytes':
      case 'base64EncodeToByteArray':
        final rawFlags = _int(args, 1) ?? 2;
        final data = LegadoJsCrypto.toBytes(_arg(args, 0));
        var encoded = (rawFlags & 8) != 0
            ? base64Url.encode(data)
            : base64.encode(data);
        if ((rawFlags & 1) != 0) {
          encoded = encoded.replaceAll('=', '');
        }
        return encoded;
      case 'cipherTransform':
      case 'cipher':
        return LegadoJsCrypto.cipherTransform(
          transformation: _str(args, 0),
          encrypt: _asBool(_arg(args, 1)),
          key: LegadoJsCrypto.toBytes(_arg(args, 2)),
          iv: _arg(args, 3) == null
              ? null
              : LegadoJsCrypto.toBytes(_arg(args, 3)),
          input: LegadoJsCrypto.toBytes(_arg(args, 4)),
          tagBits: _int(args, 5),
          aad: _arg(args, 6) == null
              ? null
              : LegadoJsCrypto.toBytes(_arg(args, 6)),
        );
      case 'rsa':
        return LegadoJsCrypto.rsaTransform(
          transformation: _str(args, 0),
          encrypt: _asBool(_arg(args, 1)),
          key: LegadoJsCrypto.toBytes(_arg(args, 2)),
          input: LegadoJsCrypto.toBytes(_arg(args, 3)),
        );
      case 'digestBytes':
        return LegadoJsCrypto.digestBytes(
          _str(args, 0),
          LegadoJsCrypto.toBytes(_arg(args, 1)),
        );
      case 'gzipCompress':
        return LegadoJsCrypto.gzipCompress(
          LegadoJsCrypto.toBytes(_arg(args, 0)),
        );
      case 'gzipDecompress':
        return LegadoJsCrypto.gzipDecompress(
          LegadoJsCrypto.toBytes(_arg(args, 0)),
        );
      case 'hmacBytes':
        return LegadoJsCrypto.hmacBytes(
          _str(args, 0),
          LegadoJsCrypto.toBytes(_arg(args, 1)),
          LegadoJsCrypto.toBytes(_arg(args, 2)),
        );
      case 'inflateBytes':
        return LegadoJsCrypto.inflateBytes(
          LegadoJsCrypto.toBytes(_arg(args, 0)),
        );
      case 'randomBytes':
        return LegadoJsCrypto.randomBytes(_int(args, 0) ?? 0);
      case 'md5Encode':
        return LegadoJsCrypto.md5Encode(_str(args, 0));
      case 'md5Encode16':
        return LegadoJsCrypto.md5Encode16(_str(args, 0));
      case 'base64Encode':
        return LegadoJsCrypto.base64Encode(
          _str(args, 0),
          flags: _int(args, 1) ?? 2,
        );
      case 'base64Decode':
        final second = _arg(args, 1);
        if (second is String) {
          return LegadoJsCrypto.base64Decode(_str(args, 0), charset: second);
        }
        return LegadoJsCrypto.base64Decode(_str(args, 0), charset: null);
      case 'base64DecodeToByteArray':
        final input = _str(args, 0);
        if (input.trim().isEmpty) return null;
        return LegadoJsCrypto.decodeBase64ToBytes(input);
      case 'hexEncodeToString':
        return LegadoJsCrypto.hexEncode(_str(args, 0));
      case 'hexDecodeToString':
        return LegadoJsCrypto.hexDecodeToString(_str(args, 0));
      case 'hexDecodeToByteArray':
        return LegadoJsCrypto.hexDecodeToBytes(_str(args, 0));
      case 'strToBytes':
        return LegadoJsCrypto.strToBytes(
          _str(args, 0),
          charset: _arg(args, 1)?.toString(),
        );
      case 'bytesToStr':
        return LegadoJsCrypto.bytesToStr(
          _arg(args, 0),
          charset: _arg(args, 1)?.toString(),
        );
      case 'encodeURI':
        return LegadoJsCrypto.encodeURI(
          _str(args, 0),
          encoding: _arg(args, 1)?.toString(),
        );
      case 'htmlFormat':
        return LegadoJsCrypto.htmlFormat(
          _str(args, 0),
          redirectUrl: _arg(args, 1)?.toString(),
        );
      case 'timeFormat':
        return LegadoJsCrypto.timeFormat(_int(args, 0) ?? 0);
      case 'timeFormatUTC':
        return LegadoJsCrypto.timeFormatUTC(
          _int(args, 0) ?? 0,
          _str(args, 1),
          _int(args, 2),
        );
      case 'randomUUID':
        return LegadoJsCrypto.randomUUID();
      case 'digestHex':
        return LegadoJsCrypto.digestHex(_str(args, 0), _str(args, 1));
      case 'digestBase64Str':
        return LegadoJsCrypto.digestBase64(_str(args, 0), _str(args, 1));
      case 'HMacHex':
        return LegadoJsCrypto.hmacHex(
          _str(args, 0),
          _str(args, 1),
          _str(args, 2),
        );
      case 'HMacBase64':
        return LegadoJsCrypto.hmacBase64(
          _str(args, 0),
          _str(args, 1),
          _str(args, 2),
        );
      case 'symmetric':
        return _symmetric(args);
      case 'aesDecodeToString':
      case 'aesBase64DecodeToString':
        return LegadoJsCrypto.symmetricDecryptString(
          transformation: _str(args, 2),
          key: _arg(args, 1),
          iv: _arg(args, 3),
          data: _str(args, 0),
        );
      case 'aesBase64DecodeToByteArray':
      case 'aesDecodeToByteArray':
        return LegadoJsCrypto.symmetricDecryptBytes(
          transformation: _str(args, 2),
          key: _arg(args, 1),
          iv: _arg(args, 3),
          data: _str(args, 0),
        );
      case 'aesDecodeArgsBase64Str':
        return LegadoJsCrypto.symmetricDecryptString(
          transformation: 'AES/${_str(args, 2)}/${_str(args, 3)}',
          key: LegadoJsCrypto.decodeBase64(_str(args, 1)),
          iv: LegadoJsCrypto.decodeBase64(_str(args, 4)),
          data: _str(args, 0),
        );
      case 'aesEncodeToString':
      case 'aesEncodeToBase64String':
        return LegadoJsCrypto.symmetricEncryptBase64(
          transformation: _str(args, 2),
          key: _arg(args, 1),
          iv: _arg(args, 3),
          data: _str(args, 0),
        );
      case 'aesEncodeToByteArray':
        return LegadoJsCrypto.symmetricEncryptBytes(
          transformation: _str(args, 2),
          key: _arg(args, 1),
          iv: _arg(args, 3),
          data: _str(args, 0),
        );
      case 'aesEncodeToBase64ByteArray':
        return utf8.encode(
          LegadoJsCrypto.symmetricEncryptBase64(
            transformation: _str(args, 2),
            key: _arg(args, 1),
            iv: _arg(args, 3),
            data: _str(args, 0),
          ),
        );
      case 'aesEncodeArgsBase64Str':
        return LegadoJsCrypto.symmetricEncryptBase64(
          transformation: 'AES/${_str(args, 2)}/${_str(args, 3)}',
          key: LegadoJsCrypto.decodeBase64(_str(args, 1)),
          iv: LegadoJsCrypto.decodeBase64(_str(args, 4)),
          data: _str(args, 0),
        );
      case 'desDecodeToString':
      case 'desBase64DecodeToString':
        return LegadoJsCrypto.symmetricDecryptString(
          transformation: _str(args, 2),
          key: _arg(args, 1),
          iv: _arg(args, 3),
          data: _str(args, 0),
        );
      case 'desEncodeToString':
        return utf8.decode(
          LegadoJsCrypto.symmetricEncryptBytes(
            transformation: _str(args, 2),
            key: _arg(args, 1),
            iv: _arg(args, 3),
            data: _str(args, 0),
          ),
          allowMalformed: true,
        );
      case 'desEncodeToBase64String':
        return LegadoJsCrypto.symmetricEncryptBase64(
          transformation: _str(args, 2),
          key: _arg(args, 1),
          iv: _arg(args, 3),
          data: _str(args, 0),
        );
      case 'tripleDESDecodeStr':
        return LegadoJsCrypto.symmetricDecryptString(
          transformation: 'DESede/${_str(args, 2)}/${_str(args, 3)}',
          key: _arg(args, 1),
          iv: _arg(args, 4),
          data: _str(args, 0),
        );
      case 'tripleDESDecodeArgsBase64Str':
        return LegadoJsCrypto.symmetricDecryptString(
          transformation: 'DESede/${_str(args, 2)}/${_str(args, 3)}',
          key: LegadoJsCrypto.decodeBase64(_str(args, 1)),
          iv: _str(args, 4),
          data: _str(args, 0),
        );
      case 'tripleDESEncodeBase64Str':
        return LegadoJsCrypto.symmetricEncryptBase64(
          transformation: 'DESede/${_str(args, 2)}/${_str(args, 3)}',
          key: _arg(args, 1),
          iv: _arg(args, 4),
          data: _str(args, 0),
        );
      case 'tripleDESEncodeArgsBase64Str':
        return LegadoJsCrypto.symmetricEncryptBase64(
          transformation: 'DESede/${_str(args, 2)}/${_str(args, 3)}',
          key: LegadoJsCrypto.decodeBase64(_str(args, 1)),
          iv: _str(args, 4),
          data: _str(args, 0),
        );
      case 'log':
      case 'logType':
        logger?.call(args.isEmpty ? '' : '${args.first}');
        return null;
      case 'toast':
      case 'longToast':
        final message = args.isEmpty ? '' : '${args.first}';
        logger?.call(message);
        _notifyUi(method == 'longToast' ? 'longToast' : 'toast', {
          'text': message,
        });
        return null;
      case 'webView':
        return _javaWebView(args);
      case 'webViewGetSource':
        return _javaWebViewGetSource(args);
      case 'webViewGetOverrideUrl':
        return _javaWebViewGetOverrideUrl(args);
      case 't2s':
      case 's2t':
        return _str(args, 0);
      case 'toURL':
        return _toUrlInfo(_str(args, 0));
      case 'sleep':
        return null;
      case 'refreshExplore':
      case 'refreshContent':
      case 'refreshTocUrl':
      case 'refreshBookInfo':
      case 'refreshBookToc':
        _notifyUi(method, const {});
        return null;
      case 'startBrowser':
      case 'startBrowserDp':
        _notifyUi('startBrowser', {
          'url': _str(args, 0),
          'title': _str(args, 1),
          'raw': _arg(args, 2)?.toString() ?? '',
        });
        return null;
      case 'startBrowserAwait':
        return _javaStartBrowserAwait(args);
      case 'showBrowser':
        _notifyUi('showBrowser', {
          'url': _str(args, 0),
          'html': _arg(args, 1)?.toString() ?? '',
          'javaScript': _arg(args, 2)?.toString() ?? '',
          'config': _arg(args, 3),
        });
        return null;
      case 'showReadingBrowser':
        _notifyUi('showReadingBrowser', {
          'url': _str(args, 0),
          'title': _str(args, 1),
        });
        return null;
      case 'reLoginView':
        _notifyUi('reLoginView', {
          'refresh': args.isEmpty ? true : _asBool(_arg(args, 0)),
        });
        return null;
      case 'reUiView':
        _notifyUi('reUiView', {
          'refresh': args.isEmpty ? true : _asBool(_arg(args, 0)),
        });
        return null;
      case 'upLoginData':
        _notifyUi('upLoginData', {'data': _arg(args, 0)});
        return null;
      case 'copyText':
        _notifyUi('copyText', {'text': _str(args, 0)});
        return null;
      case 'searchBook':
        final keyword = _str(args, 0).trim();
        var scope = '';
        final rawScope = _arg(args, 1);
        if (rawScope is String) {
          scope = rawScope;
        } else if (rawScope is Map) {
          scope = rawScope['bookSourceUrl']?.toString() ?? '';
        }
        _notifyUi('searchBook', {'keyword': keyword, 'scope': scope});
        return true;
      case 'getVerificationCode':
        final url = _str(args, 0);
        final params = <String, Object?>{'url': url};
        final request = LegadoJsPendingRequest(
          id: LegadoJsPendingRequest.buildId('verificationCode', params),
          kind: 'verificationCode',
          params: params,
        );
        final data = _memo[request.id];
        if (data == null) throw _SuspendResult([request]);
        return data['code']?.toString() ?? '';
      case 'open':
        _notifyUi('open', {
          'route': _str(args, 0),
          'url': _arg(args, 1)?.toString() ?? '',
          'title': _arg(args, 2)?.toString() ?? '',
        });
        return null;
      case 'openUrl':
        _notifyUi('openUrl', {'url': _str(args, 0)});
        return null;
      case 'qread':
        throw _UnsupportedError('java.qread 暂不支持（非轻阅读环境）');
      case 'getAppVariant':
        return 'legado';
      case 'getHeaderMap':
        return _effectiveHeaderMap(sourceData);
      case 'putHeader':
        final headerKey = _str(args, 0).trim();
        if (headerKey.isEmpty) return null;
        final headerValue = _arg(args, 1)?.toString() ?? '';
        final loginHeaders = _jsonMap(sourceData['loginHeader']);
        if (headerValue.isEmpty) {
          loginHeaders.remove(headerKey);
        } else {
          loginHeaders[headerKey] = headerValue;
        }
        sourceData['loginHeader'] = jsonEncode(loginHeaders);
        _notifyScopeChanged('source');
        return null;
      case 'getStrResponse':
        final requestUrl = _str(args, 0).trim();
        if (requestUrl.isEmpty) {
          return <String, Object?>{
            'url': '',
            'body': '',
            'statusCode': 0,
            'headers': <String, Object?>{},
            'callTimeMs': 0,
            'cookies': <String, Object?>{},
          };
        }
        return _javaRequest('connect', args);
      case 'clearCookie':
        final target = args.isEmpty
            ? (sourceData['bookSourceUrl']?.toString() ?? '')
            : _str(args, 0);
        if (target.isNotEmpty) {
          cookieStore.clear(LegadoUrlUtils.subDomain(target));
        }
        return null;
      case 'androidId':
      case 'deviceID':
        final key = sourceData['bookSourceUrl']?.toString() ?? '';
        return md5.convert(utf8.encode(key)).toString().substring(0, 16);
      case 'getSource':
        return sourceData;
      case 'getTag':
        return sourceData['bookSourceUrl']?.toString() ?? '';
      case 'getWebViewUA':
        return userAgent ?? AnalyzeUrl.defaultUserAgent;
      case 'getThemeMode':
        return '0';
      case 'getReadBookConfig':
      case 'getThemeConfig':
        return '{}';
      case 'getReadBookConfigMap':
      case 'getThemeConfigMap':
        return <String, Object?>{};
      case 'getCookie':
        if (args.length > 1) {
          return _cookieCall('getKey', args);
        }
        return _cookieCall('getCookie', args);
      case 'put':
        final key = _str(args, 0);
        final value = _str(args, 1);
        if (ruleBridge != null) return ruleBridge!.put(key, value);
        _ruleLocal[key] = value;
        return value;
      case 'getString':
        final bridge = _requireBridge('java.getString');
        final isUrl = _arg(args, 2) == true;
        return bridge.getString(
          _arg(args, 0)?.toString(),
          content: _arg(args, 1),
          isUrl: isUrl,
        );
      case 'getStringList':
        final bridge = _requireBridge('java.getStringList');
        final isUrl = _arg(args, 2) == true;
        return bridge.getStringList(
          _arg(args, 0)?.toString(),
          content: _arg(args, 1),
          isUrl: isUrl,
        );
      case 'getElement':
        final bridge = _requireBridge('java.getElement');
        final elements = bridge.getElements(
          _arg(args, 0)?.toString(),
          content: _arg(args, 1),
        );
        return elements.isEmpty ? null : elements.first;
      case 'getElements':
        final bridge = _requireBridge('java.getElements');
        return bridge.getElements(
          _arg(args, 0)?.toString(),
          content: _arg(args, 1),
        );
      case 'setContent':
        final bridge = _requireBridge('java.setContent');
        bridge.setContent(_arg(args, 0), baseUrl: _arg(args, 1)?.toString());
        return null;
      case 'jsonPath':
        final source = _arg(args, 0);
        final rule = _str(args, 1).trim();
        if (rule.isEmpty) return null;
        return AnalyzeByJsonPath(source).getObject(rule);
      case 'toString':
        final value = _arg(args, 0);
        return value == null ? 'null' : value.toString();
      case 'socketConnect':
        final host = _str(args, 0).trim();
        final port = _int(args, 1) ?? 0;
        final timeout = _int(args, 2) ?? 0;
        final params = <String, Object?>{
          'host': host,
          'port': port,
          if (timeout > 0) 'timeout': timeout,
        };
        final request = LegadoJsPendingRequest(
          id: LegadoJsPendingRequest.buildId('socketConnect', params),
          kind: 'socketConnect',
          params: params,
        );
        final data = _memo[request.id];
        if (data == null) throw _SuspendResult([request]);
        if (data['ok'] != true) {
          throw StateError(data['error']?.toString() ?? 'Socket 连接失败');
        }
        return true;
      case 'tick':
        return 0;
      case 'toNumChapter':
        final text = _str(args, 0);
        return text.replaceAllMapped(RegExp(r'第([零〇一二两三四五六七八九十百千万]+)章'), (
          match,
        ) {
          final number = _parseChineseNumber(match.group(1)!);
          if (number == null) return match.group(0)!;
          return '第$number章';
        });
      default:
        throw _UnsupportedError('java.$method 暂不支持');
    }
  }

  Object? _javaAjax(List<Object?> args) {
    final rawUrl = _arg(args, 0);
    final url = rawUrl is List
        ? (rawUrl.isEmpty ? '' : rawUrl.first.toString())
        : (rawUrl?.toString() ?? '');
    final timeout = _int(args, 1);
    final params = <String, Object?>{
      'url': url,
      if (timeout != null) 'timeout': timeout,
    };
    final request = LegadoJsPendingRequest(
      id: LegadoJsPendingRequest.buildId('ajax', params),
      kind: 'ajax',
      params: params,
    );
    final data = _memo[request.id];
    if (data == null) throw _SuspendResult([request]);
    return data['body'] ?? '';
  }

  Object? _javaAjaxAll(List<Object?> args) {
    final rawUrls = _arg(args, 0);
    final urls = rawUrls is List
        ? rawUrls
        : (rawUrls == null ? const [] : [rawUrls]);
    final missing = <LegadoJsPendingRequest>[];
    final results = <Map<String, Object?>>[];
    for (final rawUrl in urls) {
      final params = <String, Object?>{'url': rawUrl.toString()};
      final request = LegadoJsPendingRequest(
        id: LegadoJsPendingRequest.buildId('ajax', params),
        kind: 'ajax',
        params: params,
      );
      final data = _memo[request.id];
      if (data == null) {
        missing.add(request);
      } else {
        results.add(data);
      }
    }
    if (missing.isNotEmpty) throw _SuspendResult(missing);
    return results;
  }

  Object? _javaAjaxTestAll(List<Object?> args) {
    final rawUrls = _arg(args, 0);
    final urls = rawUrls is List
        ? rawUrls
        : (rawUrls == null ? const [] : [rawUrls]);
    final timeout = _int(args, 1);
    final missing = <LegadoJsPendingRequest>[];
    final results = <Map<String, Object?>>[];
    for (final rawUrl in urls) {
      final params = <String, Object?>{
        'url': rawUrl.toString(),
        if (timeout != null) 'timeout': timeout,
      };
      final request = LegadoJsPendingRequest(
        id: LegadoJsPendingRequest.buildId('ajax', params),
        kind: 'ajax',
        params: params,
      );
      final data = _memo[request.id];
      if (data == null) {
        missing.add(request);
      } else {
        results.add(data);
      }
    }
    if (missing.isNotEmpty) throw _SuspendResult(missing);
    return results;
  }

  Object? _javaDeleteFile(List<Object?> args) {
    final file = File(_sandboxPath(_str(args, 0)));
    if (!file.existsSync()) return false;
    file.deleteSync();
    return true;
  }

  Object? _javaDownloadFile(List<Object?> args) {
    final first = _str(args, 0).trim();
    final second = args.length > 1 ? _str(args, 1).trim() : '';
    // 兼容「十六进制数据 + 伪 URL 选项」写法：保存已解密字节。
    if (second.isNotEmpty && _looksLikeUrl(second) && _looksLikeHex(first)) {
      final bytes = LegadoJsCrypto.hexDecodeToBytes(first);
      return saveDownloadedBytes(second, bytes);
    }
    final url = first;
    final options = second.isEmpty ? null : second;
    final params = <String, Object?>{
      'url': url,
      if (options != null) 'options': options,
    };
    final request = LegadoJsPendingRequest(
      id: LegadoJsPendingRequest.buildId('downloadFile', params),
      kind: 'downloadFile',
      params: params,
    );
    final data = _memo[request.id];
    if (data == null) throw _SuspendResult([request]);
    final error = data['error'];
    if (error != null) throw StateError(error.toString());
    return data['path'] ?? '';
  }

  Object? _javaImportScript(List<Object?> args) {
    final target = _str(args, 0).trim();
    if (target.isEmpty) return '';
    if (!_looksLikeUrl(target)) {
      try {
        final file = File(_sandboxPath(target));
        if (file.existsSync()) return file.readAsStringSync();
      } catch (_) {
        // 本地不存在时继续按 URL 处理。
      }
    }
    final params = <String, Object?>{'url': target};
    final request = LegadoJsPendingRequest(
      id: LegadoJsPendingRequest.buildId('importScript', params),
      kind: 'importScript',
      params: params,
    );
    final data = _memo[request.id];
    if (data == null) throw _SuspendResult([request]);
    final error = data['error'];
    if (error != null) throw StateError(error.toString());
    return data['body'] ?? '';
  }

  Object? _javaReadFile(List<Object?> args) {
    final file = File(_sandboxPath(_str(args, 0)));
    if (!file.existsSync()) {
      throw StateError('文件不存在: ${_str(args, 0)}');
    }
    return file.readAsBytesSync().toList();
  }

  Object? _javaRequest(String method, List<Object?> args) {
    final url = _str(args, 0);
    final params = <String, Object?>{'url': url};
    if (method == 'post') {
      params['body'] = _str(args, 1);
      final headers = _normalizeHeaders(_arg(args, 2));
      if (headers != null) params['headers'] = headers;
      final timeout = _int(args, 3);
      if (timeout != null) params['timeout'] = timeout;
    } else if (method == 'connect') {
      final headers = _normalizeHeaders(_arg(args, 1));
      if (headers != null) params['header'] = headers;
      final timeout = _int(args, 2);
      if (timeout != null) params['timeout'] = timeout;
    } else {
      final headers = _normalizeHeaders(_arg(args, 1));
      if (headers != null) params['headers'] = headers;
      final timeout = _int(args, 2);
      if (timeout != null) params['timeout'] = timeout;
    }
    final request = LegadoJsPendingRequest(
      id: LegadoJsPendingRequest.buildId(method, params),
      kind: method,
      params: params,
    );
    final data = _memo[request.id];
    if (data == null) throw _SuspendResult([request]);
    return data;
  }

  Object? _javaStartBrowserAwait(List<Object?> args) {
    final rawUrl = _str(args, 0).trim();
    if (rawUrl.isEmpty) {
      throw StateError('startBrowserAwait 缺少 URL');
    }
    var url = rawUrl;
    Map<String, Object?>? options;
    if (!rawUrl.toLowerCase().startsWith('data:')) {
      final comma = rawUrl.indexOf(',');
      if (comma > 0) {
        final rest = rawUrl.substring(comma + 1).trim();
        if (rest.startsWith('{')) {
          try {
            final decoded = jsonDecode(rest);
            if (decoded is Map) {
              options = decoded.map(
                (key, value) => MapEntry(key.toString(), value),
              );
              url = rawUrl.substring(0, comma).trim();
            }
          } catch (_) {
            // 保留完整 URL。
          }
        }
      }
    }
    final title = args.length > 1 ? _str(args, 1) : '';
    final refetch = args.length > 2 ? _asBool(_arg(args, 2)) : true;
    final html = args.length > 3 ? _str(args, 3) : '';
    final headers = options == null
        ? null
        : _normalizeHeaders(options['headers']);
    final params = <String, Object?>{
      'url': url,
      'title': title,
      'html': html,
      'refetch': refetch,
      if (headers != null) 'headers': headers,
      if (options != null && options['method'] != null)
        'method': options['method'].toString(),
      if (options != null && options['body'] != null)
        'body': options['body'].toString(),
    };
    final request = LegadoJsPendingRequest(
      id: LegadoJsPendingRequest.buildId('browser', params),
      kind: 'browser',
      params: params,
    );
    final data = _memo[request.id];
    if (data == null) throw _SuspendResult([request]);
    final error = data['error'];
    if (error != null) throw StateError(error.toString());
    return data;
  }

  Object? _javaWebView(List<Object?> args) {
    final cacheFirst = _asBool(_arg(args, 3));
    return _javaWebViewRequest(<String, Object?>{
      'html': _arg(args, 0)?.toString() ?? '',
      'url': _str(args, 1),
      'javaScript': _arg(args, 2)?.toString() ?? '',
      'cacheFirst': cacheFirst,
      'delayMs': 0,
    });
  }

  Object? _javaWebViewGetOverrideUrl(List<Object?> args) {
    final overrideUrlRegex = _str(args, 3);
    final cacheFirst = _asBool(_arg(args, 4));
    final delayMs = _int(args, 5) ?? 0;
    return _javaWebViewRequest(<String, Object?>{
      'html': _arg(args, 0)?.toString() ?? '',
      'url': _str(args, 1),
      'javaScript': _arg(args, 2)?.toString() ?? '',
      'overrideUrlRegex': overrideUrlRegex,
      'cacheFirst': cacheFirst,
      'delayMs': delayMs < 0 ? 0 : delayMs,
    });
  }

  Object? _javaWebViewGetSource(List<Object?> args) {
    final sourceRegex = _str(args, 3);
    final cacheFirst = _asBool(_arg(args, 4));
    final delayMs = _int(args, 5) ?? 0;
    return _javaWebViewRequest(<String, Object?>{
      'html': _arg(args, 0)?.toString() ?? '',
      'url': _str(args, 1),
      'javaScript': _arg(args, 2)?.toString() ?? '',
      'sourceRegex': sourceRegex,
      'cacheFirst': cacheFirst,
      'delayMs': delayMs < 0 ? 0 : delayMs,
    });
  }

  Object? _javaWebViewRequest(Map<String, Object?> params) {
    final request = LegadoJsPendingRequest(
      id: LegadoJsPendingRequest.buildId('webView', params),
      kind: 'webView',
      params: params,
    );
    final data = _memo[request.id];
    if (data == null) throw _SuspendResult([request]);
    return data['body'] ?? '';
  }

  Object? _javaWriteFile(List<Object?> args) {
    final file = File(_sandboxPath(_str(args, 0)));
    file.parent.createSync(recursive: true);
    final data = _arg(args, 1);
    if (data is List) {
      final bytes = <int>[];
      for (final item in data) {
        if (item is num) {
          bytes.add(item.toInt() & 0xff);
        } else {
          bytes.addAll(LegadoJsCrypto.strToBytes(item.toString()));
        }
      }
      file.writeAsBytesSync(bytes, flush: true);
    } else {
      file.writeAsStringSync(data?.toString() ?? '', flush: true);
    }
    return true;
  }

  Object? _jsoupConnect(List<Object?> args) {
    final url = _str(args, 0);
    final rawMethod = _str(args, 1).trim();
    final method = rawMethod.isEmpty ? 'GET' : rawMethod.toUpperCase();
    final rawHeaders = _arg(args, 2);
    Map<String, String>? headers;
    if (rawHeaders is Map) {
      final map = <String, String>{};
      rawHeaders.forEach((key, value) {
        if (value != null) map[key.toString()] = value.toString();
      });
      if (map.isNotEmpty) headers = map;
    }
    final body = _arg(args, 3)?.toString();
    final timeout = _int(args, 4);
    final params = <String, Object?>{
      'url': url,
      'method': method,
      if (headers != null) 'headers': headers,
      if (body != null && body.isNotEmpty) 'body': body,
      if (timeout != null) 'timeout': timeout,
    };
    final request = LegadoJsPendingRequest(
      id: LegadoJsPendingRequest.buildId('jsoupRequest', params),
      kind: 'jsoupRequest',
      params: params,
    );
    final data = _memo[request.id];
    if (data == null) throw _SuspendResult([request]);
    final error = data['error'];
    if (error != null) throw StateError(error.toString());
    return data;
  }

  Map<String, Object?>? _normalizeHeaders(Object? raw) {
    if (raw == null) return null;
    if (raw is Map) {
      final result = <String, Object?>{};
      raw.forEach((key, value) {
        if (value != null) result[key.toString()] = value.toString();
      });
      return result.isEmpty ? null : result;
    }
    final text = raw.toString().trim();
    if (text.isEmpty) return null;
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) {
        final result = <String, Object?>{};
        decoded.forEach((key, value) {
          if (value != null) result[key.toString()] = value.toString();
        });
        return result.isEmpty ? null : result;
      }
    } catch (_) {
      // 非 JSON 的 header 字符串原样传给解析器。
    }
    return {'__raw__': text};
  }

  Object? _normalizeHostResult(Object? value) {
    if (value is Uint8List) return value.toList(growable: false);
    final nodeId = jsoup.tryRegisterNode(value);
    if (nodeId != null) {
      return {'__legado_jsoup_kind__': 'node', '__legado_jsoup_id__': nodeId};
    }
    if (value is List) {
      return value.map(_normalizeHostResult).toList();
    }
    return value;
  }

  void _notifyScopeChanged(String kind) {
    if (kind != 'source') return;
    onSourceChanged?.call(_dataOf('source'));
  }

  void _notifyUi(String action, Map<String, Object?> params) {
    final scope = LegadoInteractionScope.current;
    if (!scope.isInteractive) {
      _reportSuppressedUi(action, params, scope);
      return;
    }
    final handler = uiHandler;
    if (handler == null) return;
    final enriched = <String, Object?>{
      ...params,
      'source': sourceData,
      'book': bookData,
      'chapter': chapterData,
    };
    try {
      handler(action, enriched);
    } catch (error) {
      logger?.call('UI 动作 $action 执行失败: $error');
    }
  }

  /// 非交互模式下丢弃 Toast 与页面跳转；需要用户处理的交互上报给调用方。
  void _reportSuppressedUi(
    String action,
    Map<String, Object?> params,
    LegadoInteractionScope scope,
  ) {
    final LegadoInteractionKind? kind = switch (action) {
      'startBrowser' ||
      'showBrowser' ||
      'showReadingBrowser' => LegadoInteractionKind.browser,
      'reLoginView' || 'reUiView' => LegadoInteractionKind.login,
      'open' =>
        params['route']?.toString().trim().toLowerCase() == 'login'
            ? LegadoInteractionKind.login
            : null,
      _ => null,
    };
    if (kind == null) return;
    final source = sourceData;
    scope.report(
      kind: kind,
      sourceKey: source['bookSourceUrl']?.toString() ?? '',
      sourceName: source['bookSourceName']?.toString() ?? '',
      url: params['url']?.toString() ?? '',
    );
  }

  LegadoJsRuleBridge _requireBridge(String method) {
    final bridge = ruleBridge;
    if (bridge == null) {
      throw _UnsupportedError('当前上下文不支持 $method');
    }
    return bridge;
  }

  String _sandboxPath(String rawPath) {
    var path = rawPath.trim();
    if (path.startsWith('file://')) {
      try {
        path = Uri.parse(path).toFilePath();
      } catch (_) {
        // 当作普通路径处理。
      }
    }
    if (path.isEmpty) throw StateError('文件路径为空');
    final root = p.normalize(_filesDirectory().absolute.path);
    final candidate = p.isAbsolute(path)
        ? p.normalize(path)
        : p.normalize(p.join(root, path));
    final prefix = root.endsWith(p.separator) ? root : '$root${p.separator}';
    if (candidate != root && !candidate.startsWith(prefix)) {
      throw StateError('不允许访问沙箱外文件: $rawPath');
    }
    return candidate;
  }

  // ---------------------------------------------------------------------------
  // source.* / book.* / chapter.*
  // ---------------------------------------------------------------------------

  Object? _scopeCall(String kind, String method, List<Object?> args) {
    final data = _dataOf(kind);
    switch (method) {
      case 'getKey':
      case 'getBookSourceUrl':
        return data['bookSourceUrl']?.toString() ??
            data['url']?.toString() ??
            '';
      case 'getLoginUiJs':
        final loginUi = data['loginUi']?.toString() ?? '';
        final match = RegExp(
          r'^\s*@js:([\s\S]*)$|^\s*<js>([\s\S]*?)</js>\s*$',
          caseSensitive: false,
        ).firstMatch(loginUi);
        if (match == null) return null;
        return (match.group(1) ?? match.group(2) ?? '').trim();
      case 'getSource':
        return data;
      case 'getVariable':
        if (kind == 'source') {
          return data['variable']?.toString() ?? '';
        }
        final variables = _variableMap(data);
        final key = _str(args, 0);
        return variables[key] ?? data[key]?.toString() ?? '';
      case 'putVariable':
        if (kind == 'source') {
          data['variable'] = _str(args, 0);
        } else {
          final variables = _variableMap(data);
          variables[_str(args, 0)] = _str(args, 1);
          data['variable'] = jsonEncode(variables);
        }
        _notifyScopeChanged(kind);
        return null;
      case 'get':
        final variables = _variableMap(data);
        return variables[_str(args, 0)] ?? '';
      case 'put':
        final variables = _variableMap(data);
        final key = _str(args, 0);
        final value = _str(args, 1);
        variables[key] = value;
        data['variable'] = jsonEncode(variables);
        _notifyScopeChanged(kind);
        return value;
      case 'setVariable':
        if (kind == 'source') {
          data['variable'] = _str(args, 0);
        } else {
          final variables = _variableMap(data);
          variables[_str(args, 0)] = _str(args, 1);
          data['variable'] = jsonEncode(variables);
        }
        _notifyScopeChanged(kind);
        return null;
      case 'getHeaderMap':
        return _jsonMap(data['header']);
      case 'getLoginHeader':
        return data['loginHeader']?.toString() ?? '';
      case 'getLoginHeaderMap':
        return _jsonMap(data['loginHeader']);
      case 'putLoginHeader':
        final value = _arg(args, 0);
        final headerText = value is String ? value : jsonEncode(value ?? '');
        data['loginHeader'] = headerText;
        final headerMap = _jsonMap(headerText);
        String? cookie;
        for (final entry in headerMap.entries) {
          if (entry.key.toLowerCase() == 'cookie') {
            cookie = entry.value?.toString();
            break;
          }
        }
        if (cookie != null && cookie.trim().isNotEmpty) {
          cookieStore.replaceCookie(_sourceCookieKey(data), cookie);
        }
        _notifyScopeChanged(kind);
        return null;
      case 'removeLoginHeader':
        data.remove('loginHeader');
        cookieStore.clear(_sourceCookieKey(data));
        _notifyScopeChanged(kind);
        return null;
      case 'getLoginInfo':
        return data['loginInfo']?.toString() ?? '';
      case 'getLoginInfoMap':
        return _jsonMap(data['loginInfo']);
      case 'putLoginInfo':
        final value = _arg(args, 0);
        data['loginInfo'] = value is String
            ? value
            : jsonEncode(value ?? const {});
        _notifyScopeChanged(kind);
        return null;
      case 'removeLoginInfo':
        data.remove('loginInfo');
        _notifyScopeChanged(kind);
        return null;
      case 'hasLogin':
        return (data['loginUrl']?.toString() ?? '').trim().isNotEmpty ||
            _hasLoginForm(data['loginUi']) ||
            (data['loginInfo']?.toString() ?? '').isNotEmpty;
      case 'hasLoginForm':
        return _hasLoginForm(data['loginUi']);
      case 'isLoginUiV2':
        return _isLoginUiV2(data['loginUi']);
      case 'putCustomVariable':
        if (args.length >= 2) {
          final variables = _variableMap(data);
          variables[_str(args, 0)] = _str(args, 1);
          data['variable'] = jsonEncode(variables);
        } else {
          data['customVariable'] = _str(args, 0);
        }
        return null;
      case 'setUseReplaceRule':
        final useReplaceRule = _asBool(_arg(args, 0));
        data['useReplaceRule'] = useReplaceRule;
        return _readConfigMap(data)..['useReplaceRule'] = useReplaceRule;
      case 'setReverseToc':
        final reverseToc = _asBool(_arg(args, 0));
        data['reverseToc'] = reverseToc;
        return _readConfigMap(data)..['reverseToc'] = reverseToc;
      case 'setType':
        final rawType = _arg(args, 0);
        final type = rawType is num
            ? rawType.toInt()
            : int.tryParse(rawType?.toString() ?? '');
        if (type != null) data['type'] = type;
        return null;
      case 'putLyric':
        data['lyric'] = _str(args, 0);
        return null;
      case 'putImgUrl':
        data['imgUrl'] = _str(args, 0);
        return null;
      case 'update':
      case 'refreshExplore':
      case 'refreshJSLib':
      case 'refreshBookInfo':
      case 'refreshBookToc':
      case 'refreshContent':
        return null;
      default:
        throw _UnsupportedError('$kind.$method 暂不支持');
    }
  }

  String _sourceCookieKey(Map<String, Object?> data) {
    final sourceKey = data['bookSourceUrl']?.toString() ?? '';
    if (sourceKey.isEmpty) return '';
    if (LegadoUrlUtils.baseUrlOf(sourceKey) != null) {
      return LegadoUrlUtils.subDomain(sourceKey);
    }
    return sourceKey;
  }

  Object? _symmetric(List<Object?> args) {
    final op = _str(args, 0);
    final transformation = _str(args, 1);
    final key = _arg(args, 2);
    final iv = _arg(args, 3);
    final data = _arg(args, 4);
    switch (op) {
      case 'encrypt':
        return LegadoJsCrypto.symmetricEncryptBytes(
          transformation: transformation,
          key: key,
          iv: iv,
          data: data?.toString() ?? '',
        );
      case 'encryptBase64':
        return LegadoJsCrypto.symmetricEncryptBase64(
          transformation: transformation,
          key: key,
          iv: iv,
          data: data?.toString() ?? '',
        );
      case 'encryptHex':
        return LegadoJsCrypto.symmetricEncryptHex(
          transformation: transformation,
          key: key,
          iv: iv,
          data: data?.toString() ?? '',
        );
      case 'decrypt':
        return LegadoJsCrypto.symmetricDecryptBytes(
          transformation: transformation,
          key: key,
          iv: iv,
          data: data,
        );
      case 'decryptStr':
        return LegadoJsCrypto.symmetricDecryptString(
          transformation: transformation,
          key: key,
          iv: iv,
          data: data,
        );
      default:
        throw _UnsupportedError('java 对称加密操作暂不支持: $op');
    }
  }

  // ---------------------------------------------------------------------------
  // 参数辅助
  // ---------------------------------------------------------------------------

  static Object? _arg(List<Object?> args, int index) {
    return index < args.length ? args[index] : null;
  }

  static bool _asBool(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final lower = value.trim().toLowerCase();
      return lower == 'true' || lower == '1';
    }
    return false;
  }

  static Map<String, String> _cookieStringToMap(String cookie) {
    final result = <String, String>{};
    for (final pair in cookie.split(';')) {
      final index = pair.indexOf('=');
      if (index <= 0) continue;
      final name = pair.substring(0, index).trim();
      final value = pair.substring(index + 1).trim();
      if (name.isNotEmpty) result[name] = value;
    }
    return result;
  }

  static String _downloadFileName(String rawUrl, String? type) {
    var clean = rawUrl.trim();
    final optionIndex = clean.indexOf(',{');
    if (optionIndex >= 0) clean = clean.substring(0, optionIndex);
    var name = '';
    try {
      final uri = Uri.parse(clean);
      if (uri.pathSegments.isNotEmpty) name = uri.pathSegments.last;
    } catch (_) {
      // 非法 URI 时使用字符串截取。
    }
    if (name.isEmpty) name = p.basename(clean.split('?').first);
    try {
      name = Uri.decodeComponent(name);
    } catch (_) {
      // 保留原始文件名。
    }
    name = name.replaceAll(RegExp(r'[\/:*?"<>|\x00-\x1f]'), '_').trim();
    if (name.isEmpty || name == '.' || name == '..') {
      name = md5.convert(utf8.encode(clean)).toString();
    }
    if (type != null && type.isNotEmpty) {
      final ext = '.$type';
      if (!name.toLowerCase().endsWith(ext.toLowerCase())) {
        name = '$name$ext';
      }
    }
    if (name.length > 180) {
      final ext = p.extension(name);
      final stem = name.substring(0, name.length - ext.length);
      name = '${stem.substring(0, 180 - ext.length)}$ext';
    }
    return name;
  }

  static String? _downloadType(String rawUrl, String? options) {
    String? raw = options?.trim();
    if (raw == null || raw.isEmpty) {
      final index = rawUrl.indexOf(',{');
      if (index >= 0) raw = rawUrl.substring(index + 1);
    }
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final type = decoded['type']?.toString().trim() ?? '';
        final clean = type.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
        return clean.isEmpty ? null : clean;
      }
    } catch (_) {
      // 非 JSON 选项忽略。
    }
    return null;
  }

  static bool _hasLoginForm(Object? loginUi) {
    final text = loginUi?.toString().trim() ?? '';
    if (text.isEmpty) return false;
    return text.replaceAll(RegExp(r'\s+'), '') != '[]';
  }

  static int? _int(List<Object?> args, int index) {
    final value = _arg(args, index);
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static bool _isLoginUiV2(Object? loginUi) {
    final text = loginUi?.toString().trim() ?? '';
    if (!text.startsWith('{')) return false;
    try {
      final decoded = jsonDecode(text);
      return decoded is Map && decoded['version'] == 2;
    } catch (_) {
      return false;
    }
  }

  static Map<String, Object?> _jsonMap(Object? raw) {
    if (raw is Map) {
      return raw.map((key, value) => MapEntry(key.toString(), value));
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return decoded.map((key, value) => MapEntry(key.toString(), value));
        }
      } catch (_) {
        // 忽略非法 JSON。
      }
    }
    return <String, Object?>{};
  }

  static bool _looksLikeHex(String value) {
    if (value.isEmpty || value.length.isOdd) return false;
    return RegExp(r'^[0-9a-fA-F]+$').hasMatch(value);
  }

  static bool _looksLikeUrl(String value) {
    final lower = value.toLowerCase();
    return lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('//');
  }

  static Object? _normalizeJavaArg(Object? value) {
    if (value is Map) {
      if (value['__legado_javastring__'] == true) {
        return value['_value']?.toString() ?? '';
      }
      if (value['__legado_javacharset__'] == true) {
        return value['_name']?.toString() ?? '';
      }
      if (value['__legado_javabiginteger__'] == true) {
        return value['_decimal']?.toString() ?? '0';
      }
      if (value['__legado_javastringbuilder__'] == true) {
        return value['_value']?.toString() ?? '';
      }
      if (value['__legado_javalist__'] == true) {
        return _normalizeJavaArg(value['_items']);
      }
      if (value['__legado_javamap__'] == true) {
        final raw = value['_map'];
        if (raw is Map) {
          return raw.map(
            (key, item) => MapEntry(key.toString(), _normalizeJavaArg(item)),
          );
        }
        return const <String, Object?>{};
      }
      final result = <String, Object?>{};
      value.forEach((key, item) {
        result[key.toString()] = _normalizeJavaArg(item);
      });
      return result;
    }
    if (value is List) return value.map(_normalizeJavaArg).toList();
    return value;
  }

  // ---------------------------------------------------------------------------
  // 网络请求（挂起或读取记忆表）
  // ---------------------------------------------------------------------------

  static int? _parseChineseNumber(String text) {
    const digits = {
      '零': 0,
      '〇': 0,
      '一': 1,
      '二': 2,
      '两': 2,
      '三': 3,
      '四': 4,
      '五': 5,
      '六': 6,
      '七': 7,
      '八': 8,
      '九': 9,
    };
    const units = {'十': 10, '百': 100, '千': 1000, '万': 10000};
    if (text.isEmpty) return null;
    var total = 0;
    var section = 0;
    var number = 0;
    var hasDigit = false;
    for (final char in text.split('')) {
      final digit = digits[char];
      if (digit != null) {
        number = digit;
        hasDigit = true;
        continue;
      }
      final unit = units[char];
      if (unit == null) return null;
      hasDigit = true;
      if (unit == 10000) {
        section = (section + number) * unit;
        total += section;
        section = 0;
        number = 0;
      } else {
        if (number == 0) number = 1;
        section += number * unit;
        number = 0;
      }
    }
    if (!hasDigit) return null;
    return total + section + number;
  }

  static Map<String, Object?> _readConfigMap(Map<String, Object?> data) {
    final raw = data['readConfig'];
    if (raw is Map) {
      final map = raw.map((key, value) => MapEntry(key.toString(), value));
      data['readConfig'] = map;
      return map;
    }
    final map = <String, Object?>{'useReplaceRule': false, 'reverseToc': false};
    data['readConfig'] = map;
    return map;
  }

  static String _str(List<Object?> args, int index) {
    final value = _arg(args, index);
    return value == null ? '' : value.toString();
  }

  static Map<String, Object?> _toUrlInfo(String raw) {
    final uri = Uri.tryParse(raw);
    if (uri == null) {
      return {'href': raw, 'origin': ''};
    }
    final scheme = uri.scheme;
    final hasAuthority = uri.hasAuthority;
    final origin = hasAuthority ? '$scheme://${uri.authority}' : '';
    return {
      'href': uri.toString(),
      'origin': origin,
      'protocol': scheme.isEmpty ? '' : '$scheme:',
      'host': hasAuthority ? uri.host : '',
      'hostname': uri.host,
      'port': uri.port == 0 ? '' : uri.port.toString(),
      'pathname': uri.path,
      'search': uri.hasQuery ? '?${uri.query}' : '',
      'hash': uri.hasFragment ? '#${uri.fragment}' : '',
      'username': uri.userInfo,
    };
  }

  static Map<String, String> _variableMap(Map<String, Object?> data) {
    final raw = data['variable'];
    if (raw is Map) {
      return raw.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      );
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return decoded.map(
            (key, value) => MapEntry(key.toString(), value.toString()),
          );
        }
      } catch (_) {
        // 非 JSON 变量字符串。
      }
    }
    return <String, String>{};
  }
}

/// JS 宿主调用结果：请求需要异步网络解析。
class _SuspendResult {
  final List<LegadoJsPendingRequest> requests;

  const _SuspendResult(this.requests);
}

/// JS 调用了当前阶段尚未支持的能力。
class _UnsupportedError implements Exception {
  final String message;

  const _UnsupportedError(this.message);
}
