import 'dart:convert';
import 'dart:ffi';

import 'package:quickjs_engine/quickjs/ffi.dart' as quickjs_ffi;
import 'package:quickjs_engine/quickjs_engine.dart';
import 'package:source_parser/legado/js/legado_java_compat_preamble.dart';
import 'package:source_parser/legado/js/legado_js_host.dart';
import 'package:source_parser/legado/js/quickjs_interrupt.dart';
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
  static const String _preamble = r'''
(function () {
  const hostCall = globalThis.__legado_host_call__;
  let __legadoPendingSuspend = null;
  globalThis.__legado_take_pending_suspend__ = function () {
    const pending = __legadoPendingSuspend;
    __legadoPendingSuspend = null;
    return pending;
  };
  function __suspendDummy(name) {
    if (name === 'java.ajaxAll' || name === 'java.ajaxTestAll') return [];
    if (name === 'java.post' || name === 'java.get' ||
        name === 'java.head' || name === 'java.connect' ||
        name === 'java.getStrResponse' ||
        name === 'java.startBrowserAwait' ||
        name === 'jsoup.connect' || name === 'jsoupRequest') {
      return {
        body: '', statusCode: 0, message: '', url: '',
        headers: {}, cookies: {}, callTimeMs: 0, requestUrl: '',
        requestMethod: 'GET', requestHeaders: {}
      };
    }
    if (name === 'java.socketConnect') return false;
    return '';
  }
  function __call(name, args) {
    const env = hostCall(name, args || []);
    if (env && env.suspend) {
      // 不向 JS 抛出异常：真实 Legado 的网络调用会阻塞而非抛出，
      // 书源中的 try/catch 不应吞掉挂起。记录本轮首个缺失请求并返回
      // 占位值让脚本自然结束，随后由 Dart 侧补齐响应并重放脚本。
      if (__legadoPendingSuspend === null) {
        __legadoPendingSuspend = JSON.stringify(env.suspend);
      }
      return __suspendDummy(name);
    }
    if (env && env.unsupported) {
      throw new Error('__LEGADO_UNSUPPORTED__' + env.unsupported);
    }
    if (env && env.error) throw new Error(env.error);
    if (!env) return undefined;
    return __maybeWrapHostValue(env.value);
  }
  function __maybeWrapHostValue(value) {
    if (value === null || typeof value !== 'object') return value;
    if (__jsoupIsMarker(value)) {
      return __wrapJsoupNode(value.__legado_jsoup_id__);
    }
    if (Array.isArray(value)) {
      let hasSource = false;
      for (let i = 0; i < value.length; i++) {
        const item = value[i];
        if (item !== null && typeof item === 'object' &&
            (__jsoupIsMarker(item) || Array.isArray(item))) {
          hasSource = true;
          break;
        }
      }
      const result = hasSource ? value.map(__maybeWrapHostValue) : value;
      return __decorateJavaList(result);
    }
    return value;
  }
  function __decorateJavaList(arr) {
    if (!Array.isArray(arr) || typeof arr.size === 'function') return arr;
    const define = function (name, fn) {
      Object.defineProperty(arr, name, {
        value: fn,
        enumerable: false,
        configurable: true,
        writable: true
      });
    };
    define('size', function () { return this.length; });
    define('isEmpty', function () { return this.length === 0; });
    define('get', function (i) { return this[Number(i)]; });
    define('contains', function (v) { return this.indexOf(v) >= 0; });
    define('toArray', function () { return this.slice(); });
    return arr;
  }
  globalThis.__legado_call__ = __call;
  function __wrapHeaderAccessor(headers) {
    const raw = headers || {};
    function lookup(name) {
      const lower = String(name).toLowerCase();
      for (const key in raw) {
        if (Object.prototype.hasOwnProperty.call(raw, key) &&
            String(key).toLowerCase() === lower) {
          const value = raw[key];
          if (Array.isArray(value)) {
            return value.length ? value.map(function (item) { return String(item); }) : null;
          }
          if (value == null) return null;
          return [String(value)];
        }
      }
      return null;
    }
    const accessor = {
      get: function (name) {
        const values = lookup(name);
        return values && values.length ? String(values[0]) : null;
      },
      containsKey: function (name) { return lookup(name) !== null; },
      values: function (name) {
        const values = lookup(name);
        return values ? values.slice() : [];
      },
      keySet: function () { return Object.keys(raw); },
      entrySet: function () { return Object.keys(raw); },
      toString: function () {
        const parts = [];
        for (const key in raw) {
          if (Object.prototype.hasOwnProperty.call(raw, key)) {
            const value = raw[key];
            parts.push(String(key) + ': ' +
              (Array.isArray(value) ? String(value[0]) : String(value)));
          }
        }
        return parts.join('\n');
      }
    };
    for (const key in raw) {
      if (Object.prototype.hasOwnProperty.call(raw, key) &&
          !Object.prototype.hasOwnProperty.call(accessor, key)) {
        accessor[key] = raw[key];
      }
    }
    return accessor;
  }
  function __wrapResponse(data) {
    if (!data) return null;
    const headers = data.headers || {};
    function header(name) {
      const lower = String(name).toLowerCase();
      for (const key in headers) {
        if (Object.prototype.hasOwnProperty.call(headers, key) &&
            key.toLowerCase() === lower) {
          const value = headers[key];
          if (Array.isArray(value)) return value.length ? String(value[0]) : '';
          if (value == null) return null;
          return String(value);
        }
      }
      return null;
    }
    return {
      __legado_response__: true,
      __legado_response_data__: data,
      body: function () { return data.body == null ? '' : String(data.body); },
      statusCode: function () { return data.statusCode || 0; },
      code: function () { return data.statusCode || 0; },
      message: function () { return data.message || ''; },
      statusMessage: function () { return data.message || ''; },
      url: function () { return data.url || ''; },
      header: header,
      headers: function () { return __wrapHeaderAccessor(headers); },
      cookies: function () { return data.cookies || {}; },
      callTime: function () { return data.callTimeMs || 0; },
      isSuccessful: function () {
        const code = data.statusCode || 0;
        return code >= 200 && code < 300;
      },
      request: function () {
        const requestUrl = data.requestUrl != null
          ? String(data.requestUrl) : String(data.url || '');
        return {
          url: function () { return requestUrl; },
          method: function () { return data.requestMethod || 'GET'; },
          headers: function () {
            return __wrapHeaderAccessor(data.requestHeaders || headers);
          },
          body: function () { return null; },
          toString: function () { return requestUrl; }
        };
      },
      raw: function () {
        return {
          priorResponse: function () { return null; },
          code: function () { return data.statusCode || 0; },
          message: function () { return data.message || ''; },
          isRedirect: function () { return false; }
        };
      },
      errorBody: function () { return null; },
      toString: function () { return data.body == null ? '' : String(data.body); }
    };
  }
  globalThis.__legado_wrap_response__ = __wrapResponse;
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
          return function (...args) {
            if (prefix === 'java' && args.length > 0) {
              return __call('java.' + String(prop), args);
            }
            return '[' + prefix + ']';
          };
        }
        if (typeof prop === 'symbol') return undefined;
        if (prop === 'then') return undefined;
        if (special && Object.prototype.hasOwnProperty.call(special, prop)) {
          return special[prop];
        }
        if (prefix === 'java' && globalThis.Packages &&
            globalThis.Packages.java &&
            Object.prototype.hasOwnProperty.call(
              globalThis.Packages.java, String(prop))) {
          return globalThis.Packages.java[String(prop)];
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
    source: ['getKey', 'getBookSourceUrl', 'getLoginUiJs', 'getSource',
      'getVariable', 'putVariable', 'get', 'put', 'setVariable',
      'getHeaderMap', 'getLoginHeader', 'getLoginHeaderMap', 'putLoginHeader',
      'removeLoginHeader', 'getLoginInfo', 'getLoginInfoMap', 'putLoginInfo',
      'removeLoginInfo', 'hasLogin', 'hasLoginForm', 'isLoginUiV2',
      'refreshExplore', 'refreshJSLib'],
    book: ['getVariable', 'putVariable', 'update', 'putCustomVariable',
      'setUseReplaceRule', 'setReverseToc', 'setType'],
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
            const result = __call(kind + '.' + String(prop), args);
            if (kind === 'book' &&
                (prop === 'setUseReplaceRule' || prop === 'setReverseToc') &&
                result && typeof result === 'object') {
              obj.readConfig = result;
            }
            return result;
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

  // 最小 Java 互操作兼容层（Rhino Packages.*）。
  if (typeof globalThis.Packages === 'undefined') {
    function __JavaList(initial) {
      this.__legado_javalist__ = true;
      this._items = Array.isArray(initial) ? initial.slice() : [];
    }
    __JavaList.prototype.add = function (a, b) {
      if (arguments.length >= 2) { this._items.splice(Number(a), 0, b); return; }
      this._items.push(a);
      return true;
    };
    __JavaList.prototype.get = function (i) { return this._items[Number(i)]; };
    __JavaList.prototype.set = function (i, v) { this._items[Number(i)] = v; return v; };
    __JavaList.prototype.remove = function (i) {
      if (typeof i === 'number') return this._items.splice(i, 1)[0];
      var idx = this._items.indexOf(i);
      if (idx >= 0) { this._items.splice(idx, 1); return true; }
      return false;
    };
    __JavaList.prototype.clear = function () { this._items.length = 0; };
    __JavaList.prototype.size = function () { return this._items.length; };
    __JavaList.prototype.isEmpty = function () { return this._items.length === 0; };
    __JavaList.prototype.contains = function (v) { return this._items.indexOf(v) >= 0; };
    __JavaList.prototype.toArray = function () { return this._items.slice(); };
    function __JavaMap() {
      this.__legado_javamap__ = true;
      this._map = Object.create(null);
      this._keys = [];
    }
    __JavaMap.prototype.put = function (k, v) {
      if (!(k in this._map)) this._keys.push(k);
      this._map[k] = v;
      return this._map[k];
    };
    __JavaMap.prototype.get = function (k) { return this._map[k]; };
    __JavaMap.prototype.containsKey = function (k) { return k in this._map; };
    __JavaMap.prototype.remove = function (k) {
      var old = this._map[k]; delete this._map[k];
      var idx = this._keys.indexOf(k);
      if (idx >= 0) this._keys.splice(idx, 1);
      return old;
    };
    __JavaMap.prototype.size = function () { return this._keys.length; };
    __JavaMap.prototype.isEmpty = function () { return this._keys.length === 0; };
    __JavaMap.prototype.keySet = function () {
      var list = new __JavaList(this._keys.slice());
      return list;
    };
    __JavaMap.prototype.values = function () {
      var self = this;
      return new __JavaList(this._keys.map(function (k) { return self._map[k]; }));
    };
    if (typeof String.prototype.getBytes !== 'function') {
      String.prototype.getBytes = function (charset) {
        return __call('java.strToBytes', [String(this), charset || 'UTF-8']);
      };
    }
    globalThis.Packages = {
      java: {
        util: {
          ArrayList: __JavaList,
          HashMap: __JavaMap,
          Base64: {
            getDecoder: function () {
              return {
                decode: function (s) {
                  return __call('java.base64DecodeToByteArray', [String(s)]);
                }
              };
            },
            getEncoder: function () {
              return {
                encodeToString: function (v) {
                  return __call('java.base64Encode', [typeof v === 'string' ? v : String(v), 2]);
                }
              };
            }
          }
        },
        lang: {
          String: String,
          Thread: { sleep: function () { return null; } },
          System: { gc: function () { return null; } }
        }
      }
    };
  }

  // -------------------------------------------------------------------------
  // Packages.org.jsoup 兼容层（DOM 节点存放在 Dart 宿主中，JS 侧按编号访问）
  // -------------------------------------------------------------------------
  function __jsoupIsMarker(value) {
    return value && typeof value === 'object' &&
      value.__legado_jsoup_kind__ !== undefined &&
      value.__legado_jsoup_id__ !== undefined;
  }
  function __jsoupIdOf(value) {
    if (value && typeof value === 'object') return value.__legado_jsoup_id__;
    return value;
  }
  function __makeElements(ids) {
    const list = (ids || []).map(function (id) { return __wrapJsoupNode(id); });
    function define(name, fn) {
      Object.defineProperty(list, name, { value: fn, enumerable: false });
    }
    define('size', function () { return this.length; });
    define('isEmpty', function () { return this.length === 0; });
    define('get', function (index) { return this[Number(index)]; });
    define('first', function () { return this.length ? this[0] : null; });
    define('last', function () { return this.length ? this[this.length - 1] : null; });
    define('eq', function (index) {
      let i = Number(index);
      if (i < 0) i = this.length + i;
      return (i >= 0 && i < this.length)
        ? __makeElements([__jsoupIdOf(this[i])])
        : __makeElements([]);
    });
    define('toArray', function () { return this.slice(); });
    define('add', function (a, b) {
      if (arguments.length >= 2) { this.splice(Number(a), 0, b); return true; }
      this.push(a);
      return true;
    });
    define('contains', function (item) { return this.indexOf(item) >= 0; });
    define('text', function () {
      return this.map(function (e) { return e.text(); })
        .filter(function (s) { return s && s.length; }).join(' ');
    });
    define('html', function () {
      return this.map(function (e) { return e.html(); }).join('\n');
    });
    define('outerHtml', function () {
      return this.map(function (e) { return e.outerHtml(); }).join('\n');
    });
    define('attr', function (name) {
      return this.length ? this[0].attr(name) : '';
    });
    define('hasAttr', function (name) {
      return this.length ? this[0].hasAttr(name) : false;
    });
    define('hasClass', function (name) {
      return this.length ? this[0].hasClass(name) : false;
    });
    define('eachText', function () {
      return this.map(function (e) { return e.text(); })
        .filter(function (s) { return s && s.length; });
    });
    define('eachAttr', function (name) {
      return this.map(function (e) { return e.attr(name); })
        .filter(function (s) { return s && s.length; });
    });
    define('select', function (selector) {
      const ids = [];
      const seen = {};
      for (let i = 0; i < this.length; i++) {
        const found = __call('jsoup.select', [__jsoupIdOf(this[i]), String(selector)]) || [];
        for (let j = 0; j < found.length; j++) {
          if (!seen[found[j]]) { seen[found[j]] = 1; ids.push(found[j]); }
        }
      }
      return __makeElements(ids);
    });
    define('selectFirst', function (selector) {
      const all = this.select(selector);
      return all.length ? all[0] : null;
    });
    define('remove', function () {
      for (let i = 0; i < this.length; i++) this[i].remove();
    });
    return list;
  }
  function __wrapJsoupNode(id) {
    const target = {
      __legado_jsoup_kind__: 'node',
      __legado_jsoup_id__: id
    };
    function elementsFrom(ids) { return __makeElements(ids || []); }
    function singleFrom(result) {
      return result === null || result === undefined ? null : __wrapJsoupNode(result);
    }
    const methods = {
      select: function (selector) {
        return elementsFrom(__call('jsoup.select', [id, String(selector)]));
      },
      selectFirst: function (selector) {
        return singleFrom(__call('jsoup.selectFirst', [id, String(selector)]));
      },
      text: function () { const v = __call('jsoup.text', [id]); return v == null ? '' : String(v); },
      ownText: function () { const v = __call('jsoup.ownText', [id]); return v == null ? '' : String(v); },
      wholeText: function () { const v = __call('jsoup.wholeText', [id]); return v == null ? '' : String(v); },
      html: function () { const v = __call('jsoup.html', [id]); return v == null ? '' : String(v); },
      outerHtml: function () { const v = __call('jsoup.outerHtml', [id]); return v == null ? '' : String(v); },
      attr: function (name) { const v = __call('jsoup.attr', [id, String(name)]); return v == null ? '' : String(v); },
      absUrl: function (name) { const v = __call('jsoup.attr', [id, 'abs:' + String(name)]); return v == null ? '' : String(v); },
      hasAttr: function (name) { return !!__call('jsoup.hasAttr', [id, String(name)]); },
      hasClass: function (name) { return !!__call('jsoup.hasClass', [id, String(name)]); },
      id: function () { const v = __call('jsoup.id', [id]); return v == null ? '' : String(v); },
      className: function () { const v = __call('jsoup.className', [id]); return v == null ? '' : String(v); },
      classNames: function () { return __call('jsoup.classNames', [id]) || []; },
      tagName: function () { const v = __call('jsoup.tagName', [id]); return v == null ? '' : String(v); },
      nodeName: function () { return this.tagName(); },
      val: function () { const v = __call('jsoup.val', [id]); return v == null ? '' : String(v); },
      children: function () { return elementsFrom(__call('jsoup.children', [id])); },
      child: function (index) { return singleFrom(__call('jsoup.child', [id, Number(index)])); },
      parent: function () { return singleFrom(__call('jsoup.parent', [id])); },
      parentNode: function () { return singleFrom(__call('jsoup.parent', [id])); },
      parents: function () { return elementsFrom(__call('jsoup.parents', [id])); },
      siblingElements: function () { return elementsFrom(__call('jsoup.siblingElements', [id])); },
      nextElementSibling: function () { return singleFrom(__call('jsoup.nextElementSibling', [id])); },
      previousElementSibling: function () { return singleFrom(__call('jsoup.previousElementSibling', [id])); },
      nextSibling: function () { return singleFrom(__call('jsoup.nextSibling', [id])); },
      previousSibling: function () { return singleFrom(__call('jsoup.previousSibling', [id])); },
      getElementsByTag: function (tag) { return elementsFrom(__call('jsoup.getElementsByTag', [id, String(tag)])); },
      getElementsByClass: function (cls) { return elementsFrom(__call('jsoup.getElementsByClass', [id, String(cls)])); },
      getElementsByAttribute: function (name) { return elementsFrom(__call('jsoup.getElementsByAttribute', [id, String(name)])); },
      getElementsByAttributeValue: function (name, value) {
        return elementsFrom(__call('jsoup.getElementsByAttributeValue', [id, String(name), String(value)]));
      },
      getElementsContainingText: function (text) {
        return elementsFrom(__call('jsoup.getElementsContainingText', [id, String(text)]));
      },
      getElementsContainingOwnText: function (text) {
        return elementsFrom(__call('jsoup.getElementsContainingOwnText', [id, String(text)]));
      },
      getElementById: function (elementId) {
        return singleFrom(__call('jsoup.getElementById', [id, String(elementId)]));
      },
      title: function () { const v = __call('jsoup.title', [id]); return v == null ? '' : String(v); },
      baseUri: function () { const v = __call('jsoup.baseUri', [id]); return v == null ? '' : String(v); },
      body: function () { return this.selectFirst('body'); },
      head: function () { return this.selectFirst('head'); },
      remove: function () { __call('jsoup.remove', [id]); },
      empty: function () { __call('jsoup.empty', [id]); },
      clone: function (deep) { return singleFrom(__call('jsoup.clone', [id, deep !== false])); },
      append: function (html) { __call('jsoup.append', [id, String(html)]); return this; },
      is: function (selector) {
        const all = __call('jsoup.select', [id, String(selector)]) || [];
        for (let i = 0; i < all.length; i++) {
          if (Number(all[i]) === Number(id)) return true;
        }
        return false;
      }
    };
    return new Proxy(target, {
      get: function (obj, prop) {
        if (typeof prop === 'symbol') return obj[prop];
        if (prop in obj) return obj[prop];
        if (prop === 'toString' || prop === 'valueOf') {
          return function () {
            const v = __call('jsoup.outerHtml', [id]);
            return v == null ? '' : String(v);
          };
        }
        if (Object.prototype.hasOwnProperty.call(methods, prop)) return methods[prop];
        return undefined;
      }
    });
  }
  function __wrapJsoupDeep(value) {
    if (value === null || value === undefined || typeof value !== 'object') return value;
    if (value.__legado_response__ === true) return __wrapResponse(value);
    if (value.__legado_input_stream__ === true) {
      return new Packages.java.io.ByteArrayInputStream(value.bytes || []);
    }
    if (__jsoupIsMarker(value)) return __wrapJsoupNode(value.__legado_jsoup_id__);
    if (Array.isArray(value)) return value.map(__wrapJsoupDeep);
    const out = {};
    for (const key in value) {
      if (Object.prototype.hasOwnProperty.call(value, key)) {
        out[key] = __wrapJsoupDeep(value[key]);
      }
    }
    return out;
  }

  function __JsoupConnection(url) {
    this._url = String(url);
    this._headers = {};
    this._method = 'GET';
    this._body = null;
    this._timeout = null;
  }
  __JsoupConnection.prototype.header = function (name, value) {
    this._headers[String(name)] = String(value);
    return this;
  };
  __JsoupConnection.prototype.headers = function (values) {
    if (values) {
      for (const key in values) {
        if (Object.prototype.hasOwnProperty.call(values, key) && values[key] != null) {
          this._headers[key] = String(values[key]);
        }
      }
    }
    return this;
  };
  __JsoupConnection.prototype.userAgent = function (ua) {
    return this.header('User-Agent', ua);
  };
  __JsoupConnection.prototype.cookie = function (cookie) {
    return this.header('Cookie', cookie);
  };
  __JsoupConnection.prototype.method = function (value) {
    let text = String(value || 'GET');
    const dot = text.lastIndexOf('.');
    if (dot >= 0) text = text.substring(dot + 1);
    this._method = text.toUpperCase();
    return this;
  };
  __JsoupConnection.prototype.timeout = function (ms) {
    this._timeout = Number(ms);
    return this;
  };
  __JsoupConnection.prototype.requestBody = function (body) {
    this._body = String(body);
    return this;
  };
  __JsoupConnection.prototype.data = function (a, b) {
    if (arguments.length >= 2) {
      this._body = (this._body ? this._body + '&' : '') +
        encodeURIComponent(String(a)) + '=' + encodeURIComponent(String(b));
    } else if (a && typeof a === 'object') {
      for (const key in a) {
        if (Object.prototype.hasOwnProperty.call(a, key)) {
          this.data(key, a[key]);
        }
      }
    }
    return this;
  };
  __JsoupConnection.prototype.ignoreContentType = function () { return this; };
  __JsoupConnection.prototype.ignoreHttpErrors = function () { return this; };
  __JsoupConnection.prototype.execute = function () {
    const result = __call('jsoup.connect', [
      this._url, this._method, this._headers, this._body, this._timeout
    ]);
    return __wrapResponse(result);
  };
  __JsoupConnection.prototype.response = function () { return this.execute(); };
  __JsoupConnection.prototype.get = function () {
    this._method = 'GET';
    return this.execute();
  };
  __JsoupConnection.prototype.post = function () {
    this._method = 'POST';
    return this.execute();
  };
  __JsoupConnection.prototype.delete = function () {
    this._method = 'DELETE';
    return this.execute();
  };
  __JsoupConnection.prototype.put = function () {
    this._method = 'PUT';
    return this.execute();
  };

  const __JsoupObject = {
    parse: function (html, baseUrl) {
      const text = html == null ? '' : String(html);
      const base = baseUrl == null ? '' : String(baseUrl);
      const id = __call('jsoup.parse', [text, base]);
      return __wrapJsoupNode(id);
    },
    connect: function (url) {
      return new __JsoupConnection(url);
    }
  };
  const __JsoupConnectionClass = {
    Method: {
      GET: 'GET', POST: 'POST', HEAD: 'HEAD', PUT: 'PUT',
      DELETE: 'DELETE', PATCH: 'PATCH', OPTIONS: 'OPTIONS', TRACE: 'TRACE'
    }
  };
  const __JsoupParser = {
    unescapeEntities: function (text, inAttribute) {
      return __call('jsoup.unescapeEntities', [String(text), !!inAttribute]);
    }
  };
  globalThis.Packages.org = globalThis.Packages.org || {};
  globalThis.Packages.org.jsoup = {
    Jsoup: __JsoupObject,
    Connection: __JsoupConnectionClass,
    parser: { Parser: __JsoupParser }
  };
  globalThis.Packages.org.jsoup.nodes = {};
  if (typeof globalThis.org === 'undefined') globalThis.org = globalThis.Packages.org;
  if (typeof globalThis.Jsoup === 'undefined') globalThis.Jsoup = __JsoupObject;

  globalThis.__legado_set_global__ = function (key, value) {
    globalThis[key] = __wrapJsoupDeep(value);
    return true;
  };
})();
''';

  final LegadoJsHost host;
  final LegadoJsRequestResolver? resolver;
  final LegadoJsRuntime? fallback;
  final int maxReplay;

  /// 单次脚本求值的最长执行时间；超时后由原生中断处理器终止脚本。
  final Duration evaluationTimeout;

  JavascriptRuntime? _engine;
  Pointer<Void>? _runtimePointer;
  JSInvokable? _setGlobal;
  JSInvokable? _bindObject;
  Object? _engineError;
  bool _engineFailed = false;
  final Set<String> _boundKeys = {};
  final List<LegadoJsRuleBridge> _ruleStack = [];

  final Set<String> _loadedLibraries = {};

  LegadoQuickJsRuntime({
    LegadoJsHost? host,
    this.resolver,
    this.fallback,
    this.maxReplay = 8,
    this.evaluationTimeout = const Duration(seconds: 5),
  }) : host = host ?? LegadoJsHost();

  bool get isEngineAvailable => _engine != null && !_engineFailed;

  void dispose() {
    final engine = _engine;
    _engine = null;
    _runtimePointer = null;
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

  @override
  void ensureJsLibrary(String script, Map<String, Object?> bindings) {
    final trimmed = script.trim();
    if (trimmed.isEmpty || _loadedLibraries.contains(trimmed)) return;
    _loadedLibraries.add(trimmed);
    try {
      _evaluate(trimmed, bindings, isolateScope: false);
    } catch (_) {
      _loadedLibraries.remove(trimmed);
      rethrow;
    }
  }

  @override
  Object? evaluate(String script, Map<String, Object?> bindings) {
    return _evaluate(script, bindings, isolateScope: true);
  }

  Object? _evaluate(
    String script,
    Map<String, Object?> bindings, {
    required bool isolateScope,
  }) {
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
        _setGlobal!.invoke([key, _jsSafeBinding(entry.value)]);
        _boundKeys.add(key);
      }
      // 用块作用域隔离单次规则脚本的 let/const 声明，避免网络请求
      // 挂起重放时在同一 QuickJS 上下文中重复声明报错。jsLib 不隔离，
      // 以便其顶层函数/常量继续对后续规则可见。
      final source = isolateScope ? '{\n$script\n}' : script;
      final runtimePointer = _runtimePointer;
      JsEvalResult? result;
      JsEvalResult? pending;
      var timedOut = false;
      if (runtimePointer != null) {
        QuickJsInterruptGuard.begin(runtimePointer, evaluationTimeout);
      }
      try {
        result = runtime.evaluate(source);
        if (runtimePointer != null) {
          timedOut = QuickJsInterruptGuard.hasTimedOut(runtimePointer);
        }
        if (!timedOut) {
          pending = runtime.evaluate(
            'globalThis.__legado_take_pending_suspend__'
            ' ? __legado_take_pending_suspend__() : null',
          );
          if (runtimePointer != null) {
            timedOut = QuickJsInterruptGuard.hasTimedOut(runtimePointer);
          }
        }
      } finally {
        if (runtimePointer != null) {
          QuickJsInterruptGuard.end(runtimePointer);
        }
      }
      if (timedOut) {
        throw LegadoJsTimeoutException(evaluationTimeout);
      }
      if (pending != null && !pending.isError) {
        final rawPending = pending.rawResult;
        if (rawPending is String && rawPending.isNotEmpty) {
          final suspended = _decodeSuspendPayload(rawPending);
          if (suspended != null) throw suspended;
        }
      }
      if (result.isError) {
        throw _convertError(result);
      }
      return host.jsoup.resolveValue(result.rawResult);
    } finally {
      for (final kind in pushedScopes) {
        host.popScope(kind);
      }
    }
  }

  @override
  Future<Object?> evaluateAsync(
    String script,
    Map<String, Object?> bindings,
  ) {
    return runWithReplay(() => evaluate(script, bindings));
  }

  @override
  void popRule() {
    if (_ruleStack.isNotEmpty) _ruleStack.removeLast();
    host.ruleBridge = _ruleStack.isEmpty ? null : _ruleStack.last;
  }

  @override
  void pushRule(LegadoJsRuleBridge bridge) {
    _ruleStack.add(bridge);
    host.ruleBridge = bridge;
  }

  @override
  Map<String, Object?>? readReplayMemo(String id) => host.getMemo(id);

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

  @override
  Never suspendForReplay(LegadoJsPendingRequest request) {
    throw LegadoJsSuspendException([request]);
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
      final suspended = _decodeSuspendPayload(payload);
      if (suspended != null) return suspended;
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

  LegadoJsSuspendException? _decodeSuspendPayload(String payload) {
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
    return null;
  }

  JavascriptRuntime? _ensureRuntime() {
    if (_engine != null) return _engine;
    if (_engineFailed) return null;
    try {
      // quickjs_engine 不会在释放运行时后移除 runtimeOpaques 条目，
      // 新运行时可能复用旧地址；因此记录创建前的 opaque 值，通过地址新增或
      // opaque 实例替换两种方式识别本次创建的运行时。
      final runtimesBefore = <int, Object?>{
        for (final entry in quickjs_ffi.runtimeOpaques.entries)
          entry.key.address: entry.value,
      };
      final runtime = getJavascriptRuntime(xhr: false);
      final rawSetGlobal = runtime
          .evaluate('(k, v) => { globalThis[k] = v; return true; }')
          .rawResult as JSInvokable;
      rawSetGlobal.invoke([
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
      final compat = runtime.evaluate(legadoJavaCompatPreamble);
      if (compat.isError) {
        throw LegadoJsException(
          '初始化 Java 兼容层失败: ${compat.stringResult}',
        );
      }
      final setGlobal =
          runtime.evaluate('globalThis.__legado_set_global__').rawResult;
      if (setGlobal is! JSInvokable) {
        throw LegadoJsException('初始化 JS 运行环境失败: 无法获取绑定函数');
      }
      final bindObject =
          runtime.evaluate('globalThis.__legado_bind_object__').rawResult;
      if (bindObject is! JSInvokable) {
        throw LegadoJsException('初始化 JS 运行环境失败: 无法获取绑定函数');
      }
      int? createdRuntime;
      for (final entry in quickjs_ffi.runtimeOpaques.entries) {
        final address = entry.key.address;
        if (!runtimesBefore.containsKey(address) ||
            !identical(runtimesBefore[address], entry.value)) {
          createdRuntime = address;
        }
      }
      if (createdRuntime != null) {
        _runtimePointer = Pointer<Void>.fromAddress(createdRuntime);
        QuickJsInterruptGuard.install(_runtimePointer!);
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

  Object? _jsSafeBinding(Object? value) {
    if (value == null || value is bool || value is num || value is String) {
      return value;
    }
    final nodeId = host.jsoup.tryRegisterNode(value);
    if (nodeId != null) {
      return {
        '__legado_jsoup_kind__': 'node',
        '__legado_jsoup_id__': nodeId,
      };
    }
    if (value is List) return value.map(_jsSafeBinding).toList();
    if (value is Map) {
      return value.map(
        (key, item) => MapEntry(key.toString(), _jsSafeBinding(item)),
      );
    }
    return value.toString();
  }

  void _resetStaleBindings(Map<String, Object?> bindings) {
    final stale =
        _boundKeys.where((key) => !bindings.containsKey(key)).toList();
    for (final key in stale) {
      _setGlobal!.invoke([key, null]);
      _boundKeys.remove(key);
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
}
