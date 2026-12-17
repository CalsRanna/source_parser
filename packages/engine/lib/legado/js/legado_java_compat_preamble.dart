/// 在 QuickJS 主预置脚本之后注入的 `Packages.java.*` 兼容实现。
///
/// 覆盖真实书源常用的 Java 加密、摘要、字节流、压缩、Base64、BigInteger、
/// StringBuilder 与字符集工具；这些类的实际运算通过宿主 `java.*` 调用完成。
const String legadoJavaCompatPreamble = r'''
(function () {
  const hostCall = globalThis.__legado_call__;
  const Packages = globalThis.Packages;
  const JString = String;

  function __call(name, args) {
    return hostCall(name, args || []);
  }

  function __isByteBuffer(value) {
    if (value === null || value === undefined) return false;
    if (typeof ArrayBuffer !== 'undefined' && value instanceof ArrayBuffer) {
      return true;
    }
    if (typeof Uint8Array !== 'undefined' && value instanceof Uint8Array) {
      return true;
    }
    return false;
  }

  function __copyBytes(value) {
    const out = new Array(value.length);
    for (let i = 0; i < value.length; i++) {
      out[i] = Number(value[i]) & 255;
    }
    return out;
  }

  function __bufferBytes(value) {
    let view = value;
    if (!(typeof Uint8Array !== 'undefined' && value instanceof Uint8Array)) {
      view = new Uint8Array(value);
    }
    const out = new Array(view.length);
    for (let i = 0; i < view.length; i++) {
      out[i] = view[i] & 255;
    }
    return out;
  }

  function __rawStrToBytes(text, charset) {
    const result = __call('java.strToBytes', [
      JString(text),
      __charsetName(charset)
    ]);
    if (result === null || result === undefined) return [];
    if (__isByteBuffer(result)) return __bufferBytes(result);
    if (Array.isArray(result)) return __copyBytes(result);
    if (result && result.__legado_javalist__) {
      return __javaBytes(result._items);
    }
    return [];
  }

  function __callBytes(name, args) {
    const result = __call(name, args);
    if (result === null || result === undefined) return [];
    if (__isByteBuffer(result)) return __bufferBytes(result);
    if (Array.isArray(result)) return __copyBytes(result);
    if (result && result.__legado_javalist__) {
      return __javaBytes(result._items);
    }
    return __javaBytes(result);
  }

  function __javaBytes(value) {
    if (value === null || value === undefined) return [];
    if (typeof value === 'string') return __rawStrToBytes(value, 'UTF-8');
    if (value && value.__legado_javastring__) {
      return __rawStrToBytes(value._value, 'UTF-8');
    }
    if (value && value.__legado_javalist__) {
      return __javaBytes(value._items);
    }
    if (__isByteBuffer(value)) return __bufferBytes(value);
    if (Array.isArray(value)) return __copyBytes(value);
    if (value && value.__legado_javabytearray__) {
      return __copyBytes(value._bytes);
    }
    if (value && value._key) return __javaBytes(value._key);
    if (value && value._iv && !value.__legado_javaspec__) {
      return __javaBytes(value._iv);
    }
    return __rawStrToBytes(JString(value), 'UTF-8');
  }

  function __charsetName(value) {
    if (value === null || value === undefined) return 'UTF-8';
    if (typeof value === 'string') return value;
    if (value.__legado_javacharset__) return value._name;
    if (typeof value.name === 'function') return JString(value.name());
    return JString(value);
  }

  // ---------------------------------------------------------------------------
  // java.lang.String / StringBuilder / System / Byte / reflect.Array
  // ---------------------------------------------------------------------------

  function __JavaString(value, a, b, c) {
    if (!(this instanceof __JavaString)) {
      return new __JavaString(value, a, b, c);
    }
    this.__legado_javastring__ = true;
    this._value = __resolveJavaStringValue(value, a, b, c);
  }

  function __resolveJavaStringValue(value, a, b, c) {
    if (value === null || value === undefined) return '';
    if (value && value.__legado_javastring__) return value._value;
    if (Array.isArray(value) || __isByteBuffer(value) ||
        (value && value.__legado_javalist__) ||
        (value && value.__legado_javabytearray__)) {
      let bytes = __javaBytes(value);
      let charset = 'UTF-8';
      if (typeof a === 'number') {
        const offset = a;
        const length = typeof b === 'number' ? b : (bytes.length - offset);
        bytes = bytes.slice(offset, offset + length);
        if (typeof c === 'string' || (c && c.__legado_javacharset__)) {
          charset = __charsetName(c);
        }
      } else if (a !== undefined && a !== null) {
        charset = __charsetName(a);
      }
      return __call('java.bytesToStr', [bytes, charset]) || '';
    }
    return JString(value);
  }

  __JavaString.prototype.toString = function () { return this._value; };
  __JavaString.prototype.valueOf = function () { return this._value; };
  __JavaString.prototype.toJSON = function () { return this._value; };
  __JavaString.prototype.length = function () { return this._value.length; };
  __JavaString.prototype.isEmpty = function () { return this._value.length === 0; };
  __JavaString.prototype.charAt = function (index) {
    return this._value.charAt(Number(index));
  };
  __JavaString.prototype.charCodeAt = function (index) {
    return this._value.charCodeAt(Number(index));
  };
  __JavaString.prototype.codePointAt = function (index) {
    return this._value.codePointAt(Number(index));
  };
  __JavaString.prototype.substring = function (start, end) {
    return end === undefined
      ? this._value.substring(Number(start))
      : this._value.substring(Number(start), Number(end));
  };
  __JavaString.prototype.subSequence = function (start, end) {
    return this.substring(start, end);
  };
  __JavaString.prototype.indexOf = function (search, from) {
    const needle = search && search.__legado_javastring__
      ? search._value : JString(search);
    return from === undefined
      ? this._value.indexOf(needle)
      : this._value.indexOf(needle, Number(from));
  };
  __JavaString.prototype.lastIndexOf = function (search, from) {
    const needle = search && search.__legado_javastring__
      ? search._value : JString(search);
    return from === undefined
      ? this._value.lastIndexOf(needle)
      : this._value.lastIndexOf(needle, Number(from));
  };
  __JavaString.prototype.contains = function (search) {
    return this.indexOf(search) >= 0;
  };
  __JavaString.prototype.startsWith = function (prefix, offset) {
    const start = offset === undefined ? 0 : Number(offset);
    return this._value.slice(start, start + JString(prefix).length) === JString(prefix);
  };
  __JavaString.prototype.endsWith = function (suffix) {
    const text = JString(suffix);
    return text.length <= this._value.length &&
      this._value.slice(this._value.length - text.length) === text;
  };
  __JavaString.prototype.equals = function (other) {
    if (other && other.__legado_javastring__) return this._value === other._value;
    return typeof other === 'string' && this._value === other;
  };
  __JavaString.prototype.equalsIgnoreCase = function (other) {
    const text = other && other.__legado_javastring__ ? other._value : JString(other);
    return this._value.toLowerCase() === text.toLowerCase();
  };
  __JavaString.prototype.compareTo = function (other) {
    const text = other && other.__legado_javastring__ ? other._value : JString(other);
    if (this._value === text) return 0;
    return this._value < text ? -1 : 1;
  };
  __JavaString.prototype.compareToIgnoreCase = function (other) {
    const text = other && other.__legado_javastring__ ? other._value : JString(other);
    const left = this._value.toLowerCase();
    const right = text.toLowerCase();
    if (left === right) return 0;
    return left < right ? -1 : 1;
  };
  __JavaString.prototype.toLowerCase = function () { return this._value.toLowerCase(); };
  __JavaString.prototype.toUpperCase = function () { return this._value.toUpperCase(); };
  __JavaString.prototype.trim = function () { return this._value.trim(); };
  __JavaString.prototype.concat = function (other) {
    return this._value + JString(other);
  };
  __JavaString.prototype.replace = function (search, replacement) {
    const needle = search && search.__legado_javastring__ ? search._value : JString(search);
    const repl = replacement && replacement.__legado_javastring__
      ? replacement._value : JString(replacement);
    return this._value.split(needle).join(repl);
  };
  __JavaString.prototype.replaceAll = function (pattern, replacement) {
    const source = pattern && pattern.__legado_javastring__ ? pattern._value : JString(pattern);
    const repl = replacement && replacement.__legado_javastring__
      ? replacement._value : JString(replacement);
    return this._value.replace(new RegExp(source, 'g'), repl);
  };
  __JavaString.prototype.replaceFirst = function (pattern, replacement) {
    const source = pattern && pattern.__legado_javastring__ ? pattern._value : JString(pattern);
    const repl = replacement && replacement.__legado_javastring__
      ? replacement._value : JString(replacement);
    return this._value.replace(new RegExp(source), repl);
  };
  __JavaString.prototype.matches = function (pattern) {
    const source = pattern && pattern.__legado_javastring__ ? pattern._value : JString(pattern);
    return new RegExp('^(?:' + source + ')$').test(this._value);
  };
  __JavaString.prototype.split = function (pattern) {
    let source = pattern && pattern.__legado_javastring__ ? pattern._value : JString(pattern);
    let parts;
    try {
      parts = this._value.split(new RegExp(source));
    } catch (e) {
      parts = this._value.split(source);
    }
    while (parts.length && parts[parts.length - 1] === '') parts.pop();
    return parts;
  };
  __JavaString.prototype.toCharArray = function () {
    return this._value.split('');
  };
  __JavaString.prototype.getBytes = function (charset) {
    return __callBytes('java.strToBytes', [
      this._value,
      __charsetName(charset)
    ]);
  };
  __JavaString.prototype.intern = function () { return this; };
  __JavaString.prototype.repeat = function (count) {
    return this._value.repeat(Number(count));
  };
  __JavaString.valueOf = function (value) {
    if (value === null || value === undefined) return 'null';
    if (value && value.__legado_javastring__) return value._value;
    return JString(value);
  };
  __JavaString.fromCharCode = function () {
    return JString.fromCharCode.apply(null, arguments);
  };

  JString.prototype.getBytes = function (charset) {
    return __rawStrToBytes(JString(this), __charsetName(charset));
  };

  function __JavaStringBuilder(initial) {
    if (!(this instanceof __JavaStringBuilder)) {
      return new __JavaStringBuilder(initial);
    }
    this.__legado_javastringbuilder__ = true;
    this._value = initial === null || initial === undefined
      ? '' : JString(initial);
  }
  __JavaStringBuilder.prototype.append = function (value) {
    if (value === null || value === undefined) {
      this._value += 'null';
    } else if (value && value.__legado_javastring__) {
      this._value += value._value;
    } else if (value && value.__legado_javastringbuilder__) {
      this._value += value._value;
    } else {
      this._value += JString(value);
    }
    return this;
  };
  __JavaStringBuilder.prototype.appendCodePoint = function (value) {
    this._value += JString.fromCodePoint(Number(value));
    return this;
  };
  __JavaStringBuilder.prototype.toString = function () { return this._value; };
  __JavaStringBuilder.prototype.valueOf = function () { return this._value; };
  __JavaStringBuilder.prototype.toJSON = function () { return this._value; };
  __JavaStringBuilder.prototype.length = function () { return this._value.length; };
  __JavaStringBuilder.prototype.charAt = function (index) {
    return this._value.charAt(Number(index));
  };
  __JavaStringBuilder.prototype.setCharAt = function (index, ch) {
    const i = Number(index);
    this._value = this._value.slice(0, i) + JString(ch) + this._value.slice(i + 1);
  };
  __JavaStringBuilder.prototype.insert = function (index, value) {
    const i = Number(index);
    const text = value && value.__legado_javastring__ ? value._value : JString(value);
    this._value = this._value.slice(0, i) + text + this._value.slice(i);
    return this;
  };
  __JavaStringBuilder.prototype.delete = function (start, end) {
    this._value = this._value.slice(0, Number(start)) + this._value.slice(Number(end));
    return this;
  };
  __JavaStringBuilder.prototype.deleteCharAt = function (index) {
    const i = Number(index);
    this._value = this._value.slice(0, i) + this._value.slice(i + 1);
    return this;
  };
  __JavaStringBuilder.prototype.replace = function (start, end, value) {
    const s = Number(start);
    const e = Number(end);
    const text = value && value.__legado_javastring__ ? value._value : JString(value);
    this._value = this._value.slice(0, s) + text + this._value.slice(e);
    return this;
  };
  __JavaStringBuilder.prototype.reverse = function () {
    this._value = this._value.split('').reverse().join('');
    return this;
  };
  __JavaStringBuilder.prototype.substring = function (start, end) {
    return end === undefined
      ? this._value.substring(Number(start))
      : this._value.substring(Number(start), Number(end));
  };
  __JavaStringBuilder.prototype.indexOf = function (search, from) {
    const text = JString(search);
    return from === undefined
      ? this._value.indexOf(text)
      : this._value.indexOf(text, Number(from));
  };
  __JavaStringBuilder.prototype.lastIndexOf = function (search, from) {
    const text = JString(search);
    return from === undefined
      ? this._value.lastIndexOf(text)
      : this._value.lastIndexOf(text, Number(from));
  };
  __JavaStringBuilder.prototype.setLength = function (length) {
    const n = Number(length);
    if (n <= 0) {
      this._value = '';
    } else if (n < this._value.length) {
      this._value = this._value.slice(0, n);
    } else {
      this._value += '\u0000'.repeat(n - this._value.length);
    }
  };
  __JavaStringBuilder.prototype.capacity = function () { return this._value.length; };
  __JavaStringBuilder.prototype.trimToSize = function () { return undefined; };
  __JavaStringBuilder.prototype.ensureCapacity = function () { return undefined; };

  const __sysProps = {};
  function __JavaByteType() {}
  __JavaByteType.TYPE = { name: 'byte', __legado_javaprimitive__: true };

  const __JavaSystem = {
    arraycopy: function (src, srcPos, dest, destPos, length) {
      const source = src && (Array.isArray(src) ? src : src._bytes);
      if (!source) return;
      const from = Number(srcPos) || 0;
      const to = Number(destPos) || 0;
      const count = Number(length) || 0;
      for (let i = 0; i < count; i++) {
        dest[to + i] = source[from + i];
      }
    },
    currentTimeMillis: function () { return Date.now(); },
    nanoTime: function () { return Date.now() * 1000000; },
    gc: function () { return undefined; },
    getProperty: function (key, defaultValue) {
      const name = JString(key);
      if (name === 'line.separator') return '\n';
      if (name === 'file.separator') return '/';
      if (name === 'path.separator') return ':';
      if (name === 'java.io.tmpdir') return '/tmp';
      if (Object.prototype.hasOwnProperty.call(__sysProps, name)) return __sysProps[name];
      return defaultValue === undefined ? null : defaultValue;
    },
    setProperty: function (key, value) {
      const name = JString(key);
      const old = Object.prototype.hasOwnProperty.call(__sysProps, name)
        ? __sysProps[name] : null;
      __sysProps[name] = JString(value);
      return old;
    },
    getenv: function () { return null; },
    exit: function () { return undefined; }
  };

  const __JavaArray = {
    newInstance: function (componentType, length) {
      const count = typeof length === 'number' ? length : Number(length) || 0;
      const fillValue = componentType && componentType.name === 'byte' ? 0 : 0;
      const result = new Array(count);
      for (let i = 0; i < count; i++) result[i] = fillValue;
      return result;
    }
  };

  // ---------------------------------------------------------------------------
  // java.nio.charset
  // ---------------------------------------------------------------------------

  function __JavaCharset(name) {
    if (!(this instanceof __JavaCharset)) return new __JavaCharset(name);
    this.__legado_javacharset__ = true;
    this._name = JString(name || 'UTF-8');
  }
  __JavaCharset.prototype.name = function () { return this._name; };
  __JavaCharset.prototype.displayName = function () { return this._name; };
  __JavaCharset.prototype.toString = function () { return this._name; };
  __JavaCharset.prototype.valueOf = function () { return this._name; };
  __JavaCharset.prototype.equals = function (other) {
    return __charsetName(other).toLowerCase() === this._name.toLowerCase();
  };
  const __charsetCache = {};
  __JavaCharset.forName = function (name) {
    const key = JString(name).toUpperCase();
    if (!__charsetCache[key]) __charsetCache[key] = new __JavaCharset(key);
    return __charsetCache[key];
  };
  const __StandardCharsets = {
    UTF_8: __JavaCharset.forName('UTF-8'),
    ISO_8859_1: __JavaCharset.forName('ISO-8859-1'),
    US_ASCII: __JavaCharset.forName('US-ASCII'),
    UTF_16: __JavaCharset.forName('UTF-16'),
    UTF_16BE: __JavaCharset.forName('UTF-16BE'),
    UTF_16LE: __JavaCharset.forName('UTF-16LE'),
    GB18030: __JavaCharset.forName('GB18030')
  };

  // ---------------------------------------------------------------------------
  // 字节流 / 压缩
  // ---------------------------------------------------------------------------

  function __readStreamAll(stream) {
    if (stream === null || stream === undefined) return [];
    if (stream && typeof stream._readAllBytes === 'function') {
      return stream._readAllBytes();
    }
    if (stream && typeof stream.toByteArray === 'function') {
      return stream.toByteArray();
    }
    if (Array.isArray(stream)) return __javaBytes(stream);
    if (stream && stream.__legado_javalist__) return __javaBytes(stream._items);
    return [];
  }

  function __streamRead(state, target, off, len) {
    if (!state || state._closed) return -1;
    const bytes = state._bytes || [];
    if (target === undefined) {
      if (state._pos >= bytes.length) return -1;
      return bytes[state._pos++] & 255;
    }
    const offset = off === undefined ? 0 : Number(off);
    const count = len === undefined ? target.length - offset : Number(len);
    const remain = bytes.length - state._pos;
    const n = Math.min(count, remain);
    if (n <= 0) return -1;
    for (let i = 0; i < n; i++) {
      target[offset + i] = bytes[state._pos + i] & 255;
    }
    state._pos += n;
    return n;
  }

  function __streamReadAllBytes(state) {
    if (!state) return [];
    const bytes = state._bytes || [];
    const result = bytes.slice(state._pos);
    state._pos = bytes.length;
    return result;
  }

  function __JavaByteArrayInputStream(data) {
    if (!(this instanceof __JavaByteArrayInputStream)) {
      return new __JavaByteArrayInputStream(data);
    }
    this._state = {
      _bytes: __javaBytes(data),
      _pos: 0,
      _closed: false
    };
  }
  __JavaByteArrayInputStream.prototype.read = function (a, b, c) {
    return __streamRead(this._state, a, b, c);
  };
  __JavaByteArrayInputStream.prototype.available = function () {
    return Math.max(0, this._state._bytes.length - this._state._pos);
  };
  __JavaByteArrayInputStream.prototype.skip = function (n) {
    const count = Number(n) || 0;
    const next = Math.min(this._state._bytes.length, this._state._pos + count);
    const skipped = next - this._state._pos;
    this._state._pos = next;
    return skipped;
  };
  __JavaByteArrayInputStream.prototype.close = function () {
    this._state._closed = true;
  };
  __JavaByteArrayInputStream.prototype.reset = function () {
    this._state._pos = 0;
  };
  __JavaByteArrayInputStream.prototype.markSupported = function () { return true; };
  __JavaByteArrayInputStream.prototype.mark = function () { return undefined; };
  __JavaByteArrayInputStream.prototype._readAllBytes = function () {
    return __streamReadAllBytes(this._state);
  };

  function __JavaByteArrayOutputStream() {
    if (!(this instanceof __JavaByteArrayOutputStream)) {
      return new __JavaByteArrayOutputStream();
    }
    this._data = [];
    this._closed = false;
  }
  __JavaByteArrayOutputStream.prototype.write = function (a, b, c) {
    if (typeof a === 'number') {
      this._data.push(Number(a) & 255);
      return;
    }
    const bytes = __javaBytes(a);
    const offset = b === undefined ? 0 : Number(b);
    const count = c === undefined ? bytes.length - offset : Number(c);
    for (let i = 0; i < count; i++) {
      this._data.push(bytes[offset + i] & 255);
    }
  };
  __JavaByteArrayOutputStream.prototype.toByteArray = function () {
    return this._data.slice();
  };
  __JavaByteArrayOutputStream.prototype.toString = function (charset) {
    return __call('java.bytesToStr', [
      this._data,
      charset === undefined ? 'UTF-8' : __charsetName(charset)
    ]) || '';
  };
  __JavaByteArrayOutputStream.prototype.size = function () { return this._data.length; };
  __JavaByteArrayOutputStream.prototype.reset = function () { this._data = []; };
  __JavaByteArrayOutputStream.prototype.flush = function () { return undefined; };
  __JavaByteArrayOutputStream.prototype.close = function () { this._closed = true; };

  function __JavaGZIPInputStream(input) {
    if (!(this instanceof __JavaGZIPInputStream)) {
      return new __JavaGZIPInputStream(input);
    }
    this._input = input;
    this._state = null;
  }
  __JavaGZIPInputStream.prototype._ensure = function () {
    if (this._state) return;
    const raw = __readStreamAll(this._input);
    const bytes = __callBytes('java.gzipDecompress', [raw]) || [];
    this._state = { _bytes: bytes, _pos: 0, _closed: false };
  };
  __JavaGZIPInputStream.prototype.read = function (a, b, c) {
    this._ensure();
    return __streamRead(this._state, a, b, c);
  };
  __JavaGZIPInputStream.prototype.available = function () {
    this._ensure();
    return Math.max(0, this._state._bytes.length - this._state._pos);
  };
  __JavaGZIPInputStream.prototype.skip = function (n) {
    this._ensure();
    const count = Number(n) || 0;
    const next = Math.min(this._state._bytes.length, this._state._pos + count);
    const skipped = next - this._state._pos;
    this._state._pos = next;
    return skipped;
  };
  __JavaGZIPInputStream.prototype.close = function () {
    if (this._state) this._state._closed = true;
  };
  __JavaGZIPInputStream.prototype._readAllBytes = function () {
    this._ensure();
    return __streamReadAllBytes(this._state);
  };

  function __JavaInflaterInputStream(input) {
    if (!(this instanceof __JavaInflaterInputStream)) {
      return new __JavaInflaterInputStream(input);
    }
    this._input = input;
    this._state = null;
  }
  __JavaInflaterInputStream.prototype._ensure = function () {
    if (this._state) return;
    const raw = __readStreamAll(this._input);
    const bytes = __callBytes('java.inflateBytes', [raw]) || [];
    this._state = { _bytes: bytes, _pos: 0, _closed: false };
  };
  __JavaInflaterInputStream.prototype.read = function (a, b, c) {
    this._ensure();
    return __streamRead(this._state, a, b, c);
  };
  __JavaInflaterInputStream.prototype.available = function () {
    this._ensure();
    return Math.max(0, this._state._bytes.length - this._state._pos);
  };
  __JavaInflaterInputStream.prototype.skip = function (n) {
    this._ensure();
    const count = Number(n) || 0;
    const next = Math.min(this._state._bytes.length, this._state._pos + count);
    const skipped = next - this._state._pos;
    this._state._pos = next;
    return skipped;
  };
  __JavaInflaterInputStream.prototype.close = function () {
    if (this._state) this._state._closed = true;
  };
  __JavaInflaterInputStream.prototype._readAllBytes = function () {
    this._ensure();
    return __streamReadAllBytes(this._state);
  };

  function __JavaGZIPOutputStream(output) {
    if (!(this instanceof __JavaGZIPOutputStream)) {
      return new __JavaGZIPOutputStream(output);
    }
    this._output = output;
    this._data = [];
    this._closed = false;
  }
  __JavaGZIPOutputStream.prototype.write = function (a, b, c) {
    if (typeof a === 'number') {
      this._data.push(Number(a) & 255);
      return;
    }
    const bytes = __javaBytes(a);
    const offset = b === undefined ? 0 : Number(b);
    const count = c === undefined ? bytes.length - offset : Number(c);
    for (let i = 0; i < count; i++) {
      this._data.push(bytes[offset + i] & 255);
    }
  };
  __JavaGZIPOutputStream.prototype.finish = function () {
    if (this._closed) return;
    const compressed = __callBytes('java.gzipCompress', [this._data]) || [];
    if (this._output && typeof this._output.write === 'function') {
      this._output.write(compressed);
    }
    this._closed = true;
  };
  __JavaGZIPOutputStream.prototype.close = function () {
    this.finish();
    if (this._output && typeof this._output.close === 'function') {
      this._output.close();
    }
  };
  __JavaGZIPOutputStream.prototype.flush = function () { return undefined; };

  function __JavaInflater(nowrap) {
    if (!(this instanceof __JavaInflater)) return new __JavaInflater(nowrap);
    this._nowrap = nowrap === undefined ? false : !!nowrap;
    this._input = null;
    this._output = null;
    this._pos = 0;
    this._finished = false;
    this._ended = false;
  }
  __JavaInflater.prototype.setInput = function (data, offset, length) {
    const bytes = __javaBytes(data);
    const start = offset === undefined ? 0 : Number(offset);
    const count = length === undefined ? bytes.length - start : Number(length);
    this._input = bytes.slice(start, start + count);
    this._output = null;
    this._pos = 0;
    this._finished = false;
    this._ended = false;
  };
  __JavaInflater.prototype._ensure = function () {
    if (this._output !== null) return;
    if (this._input === null) {
      this._output = [];
      this._finished = true;
      return;
    }
    this._output = __callBytes('java.inflateBytes', [this._input]) || [];
  };
  __JavaInflater.prototype.inflate = function (target, offset, length) {
    this._ensure();
    const o = offset === undefined ? 0 : Number(offset);
    const count = length === undefined ? target.length - o : Number(length);
    const remain = this._output.length - this._pos;
    const n = Math.min(count, remain);
    if (n > 0) {
      for (let i = 0; i < n; i++) {
        target[o + i] = this._output[this._pos + i] & 255;
      }
      this._pos += n;
    }
    if (this._pos >= this._output.length) this._finished = true;
    return n > 0 ? n : 0;
  };
  __JavaInflater.prototype.finished = function () {
    if (this._ended) return true;
    if (this._output === null) return this._input !== null && this._input.length === 0;
    return this._finished || this._pos >= this._output.length;
  };
  __JavaInflater.prototype.end = function () {
    this._ended = true;
    this._input = null;
    this._finished = true;
  };
  __JavaInflater.prototype.needsInput = function () {
    return this._input === null || this._input.length === 0;
  };
  __JavaInflater.prototype.needsDictionary = function () { return false; };
  __JavaInflater.prototype.getRemaining = function () { return 0; };
  __JavaInflater.prototype.reset = function () {
    this._input = null;
    this._output = null;
    this._pos = 0;
    this._finished = false;
    this._ended = false;
  };

  function __JavaInputStreamReader(stream, charset) {
    if (!(this instanceof __JavaInputStreamReader)) {
      return new __JavaInputStreamReader(stream, charset);
    }
    this._stream = stream;
    this._charset = __charsetName(charset);
    this._text = null;
    this._pos = 0;
    this._closed = false;
  }
  __JavaInputStreamReader.prototype._ensureText = function () {
    if (this._text !== null) return;
    const bytes = __readStreamAll(this._stream);
    this._text = __call('java.bytesToStr', [bytes, this._charset]) || '';
    this._pos = 0;
  };
  __JavaInputStreamReader.prototype.readLine = function () {
    this._ensureText();
    if (this._closed || this._pos >= this._text.length) return null;
    const start = this._pos;
    let i = start;
    while (i < this._text.length && this._text[i] !== '\n' && this._text[i] !== '\r') {
      i++;
    }
    const line = this._text.substring(start, i);
    if (i < this._text.length) {
      if (this._text[i] === '\r' && this._text[i + 1] === '\n') i += 2;
      else i += 1;
    }
    this._pos = i;
    return line;
  };
  __JavaInputStreamReader.prototype.read = function () {
    this._ensureText();
    if (this._closed || this._pos >= this._text.length) return -1;
    return this._text.charCodeAt(this._pos++);
  };
  __JavaInputStreamReader.prototype.close = function () {
    this._closed = true;
  };

  function __JavaBufferedReader(reader) {
    if (!(this instanceof __JavaBufferedReader)) {
      return new __JavaBufferedReader(reader);
    }
    this._reader = reader;
  }
  __JavaBufferedReader.prototype.readLine = function () {
    if (this._reader && typeof this._reader.readLine === 'function') {
      return this._reader.readLine();
    }
    return null;
  };
  __JavaBufferedReader.prototype.read = function () {
    if (this._reader && typeof this._reader.read === 'function') {
      return this._reader.read();
    }
    return -1;
  };
  __JavaBufferedReader.prototype.close = function () {
    if (this._reader && typeof this._reader.close === 'function') {
      this._reader.close();
    }
  };

  // ---------------------------------------------------------------------------
  // java.util.Arrays / Base64 / BigInteger
  // ---------------------------------------------------------------------------

  const __JavaArrays = {
    copyOf: function (original, newLength) {
      const source = __javaBytes(original);
      const length = Number(newLength);
      const result = new Array(Math.max(0, length));
      for (let i = 0; i < result.length; i++) {
        result[i] = i < source.length ? source[i] : 0;
      }
      return result;
    },
    copyOfRange: function (original, from, to) {
      const source = __javaBytes(original);
      const start = Number(from);
      const end = Number(to);
      const result = [];
      for (let i = start; i < end; i++) {
        result.push(i >= 0 && i < source.length ? source[i] : 0);
      }
      return result;
    },
    fill: function (array, value, from, to) {
      const start = from === undefined ? 0 : Number(from);
      const end = to === undefined ? array.length : Number(to);
      for (let i = start; i < end; i++) array[i] = value;
    },
    equals: function (a, b) {
      if (!a || !b || a.length !== b.length) return false;
      for (let i = 0; i < a.length; i++) {
        if ((a[i] & 255) !== (b[i] & 255)) return false;
      }
      return true;
    },
    toString: function (array) {
      return '[' + (array || []).join(', ') + ']';
    }
  };

  const __JavaBase64 = {
    getDecoder: function () {
      return {
        decode: function (input) {
          const value = __callBytes('java.base64DecodeToByteArray', [JString(input)]);
          return value || [];
        }
      };
    },
    getUrlDecoder: function () {
      return __JavaBase64.getDecoder();
    },
    getEncoder: function () {
      return {
        encodeToString: function (bytes) {
          return JString(__call('java.base64EncodeBytes', [
            __javaBytes(bytes), 2
          ]) || '');
        },
        encode: function (bytes) {
          const text = __JavaBase64.getEncoder().encodeToString(bytes);
          return __callBytes('java.strToBytes', [text, 'US-ASCII']) || [];
        }
      };
    },
    getUrlEncoder: function () {
      return {
        encodeToString: function (bytes) {
          return JString(__call('java.base64EncodeBytes', [
            __javaBytes(bytes), 10
          ]) || '');
        },
        encode: function (bytes) {
          const text = __JavaBase64.getUrlEncoder().encodeToString(bytes);
          return __callBytes('java.strToBytes', [text, 'US-ASCII']) || [];
        }
      };
    }
  };

  const __AndroidBase64 = {
    DEFAULT: 0,
    NO_PADDING: 1,
    NO_WRAP: 2,
    CRLF: 4,
    URL_SAFE: 8,
    NO_CLOSE: 16,
    decode: function (input, flags) {
      const value = JString(input).replace(/\s+/g, '');
      if (!value) return [];
      const decoded = __callBytes('java.base64DecodeToByteArray', [value]);
      return decoded || [];
    },
    encodeToString: function (bytes, flags) {
      const flagValue = Number(flags || 0);
      const flagsForHost =
        ((flagValue & 8) !== 0 ? 8 : 0) |
        ((flagValue & 1) !== 0 ? 1 : 0) |
        2;
      return JString(__call('java.base64EncodeBytes', [
        __javaBytes(bytes), flagsForHost
      ]) || '');
    },
    encode: function (bytes, flags) {
      const text = __AndroidBase64.encodeToString(bytes, flags);
      return __callBytes('java.strToBytes', [text, 'US-ASCII']) || [];
    }
  };

  // ---------------------------------------------------------------------------
  // android.graphics 常用兼容子集
  // ---------------------------------------------------------------------------

  function __AndroidBitmap(id) {
    if (!(this instanceof __AndroidBitmap)) return new __AndroidBitmap(id);
    this.__android_bitmap_id__ = Number(id);
  }
  __AndroidBitmap.prototype.getWidth = function () {
    return Number(__call('android.graphics.getWidth', [
      this.__android_bitmap_id__
    ]));
  };
  __AndroidBitmap.prototype.getHeight = function () {
    return Number(__call('android.graphics.getHeight', [
      this.__android_bitmap_id__
    ]));
  };
  __AndroidBitmap.prototype.getPixel = function (x, y) {
    return Number(__call('android.graphics.getPixel', [
      this.__android_bitmap_id__, Number(x), Number(y)
    ]));
  };
  __AndroidBitmap.prototype.setPixel = function (x, y, color) {
    __call('android.graphics.setPixel', [
      this.__android_bitmap_id__, Number(x), Number(y), Number(color)
    ]);
  };
  __AndroidBitmap.prototype.eraseColor = function (color) {
    __call('android.graphics.eraseColor', [
      this.__android_bitmap_id__, Number(color)
    ]);
  };
  __AndroidBitmap.prototype.isRecycled = function () {
    return Boolean(__call('android.graphics.isRecycled', [
      this.__android_bitmap_id__
    ]));
  };
  __AndroidBitmap.prototype.isMutable = function () { return true; };
  __AndroidBitmap.prototype.getConfig = function () {
    return __AndroidBitmap.Config.ARGB_8888;
  };
  __AndroidBitmap.prototype.recycle = function () {
    __call('android.graphics.recycle', [this.__android_bitmap_id__]);
  };
  __AndroidBitmap.prototype.copy = function (config, isMutable) {
    const w = this.getWidth();
    const h = this.getHeight();
    const id = __call('android.graphics.createBitmapRegion', [
      this.__android_bitmap_id__, 0, 0, w, h
    ]);
    if (id === null || id === undefined) return null;
    return new __AndroidBitmap(id);
  };
  __AndroidBitmap.prototype.compress = function (format, quality, stream) {
    if (!stream || typeof stream.write !== 'function') return false;
    const bytes = __call('android.graphics.compress', [
      this.__android_bitmap_id__,
      String(format === undefined ? 'PNG' : format),
      Number(quality === undefined ? 100 : quality)
    ]);
    if (!bytes) return false;
    stream.write(bytes, 0, bytes.length);
    return true;
  };
  __AndroidBitmap.prototype.toString = function () {
    return 'Bitmap#' + this.__android_bitmap_id__;
  };
  __AndroidBitmap.Config = {
    ARGB_8888: 'ARGB_8888',
    RGB_565: 'RGB_565',
    ARGB_4444: 'ARGB_4444',
    ALPHA_8: 'ALPHA_8'
  };
  __AndroidBitmap.CompressFormat = {
    PNG: 'PNG',
    JPEG: 'JPEG',
    WEBP: 'WEBP'
  };
  __AndroidBitmap.createBitmap = function (a, b, c, d, e) {
    if (a instanceof __AndroidBitmap) {
      const id = __call('android.graphics.createBitmapRegion', [
        a.__android_bitmap_id__,
        Number(b), Number(c), Number(d), Number(e)
      ]);
      if (id === null || id === undefined) return null;
      return new __AndroidBitmap(id);
    }
    const id = __call('android.graphics.createBitmap', [
      Number(a), Number(b)
    ]);
    if (id === null || id === undefined) return null;
    return new __AndroidBitmap(id);
  };
  __AndroidBitmap.createScaledBitmap = function (src, width, height, filter) {
    if (!(src instanceof __AndroidBitmap)) return null;
    const id = __call('android.graphics.createScaledBitmap', [
      src.__android_bitmap_id__, Number(width), Number(height)
    ]);
    if (id === null || id === undefined) return null;
    return new __AndroidBitmap(id);
  };

  function __androidStreamBytes(stream) {
    let bytes = __readStreamAll(stream);
    if (bytes && bytes.length > 0) return bytes;
    if (stream && typeof stream.read === 'function') {
      const out = [];
      try {
        let value;
        while ((value = stream.read()) !== -1) {
          if (value === null || value === undefined) break;
          out.push(Number(value) & 255);
        }
      } catch (_) {}
      return out;
    }
    return bytes || [];
  }

  const __AndroidBitmapFactory = {
    decodeByteArray: function (data, offset, length) {
      const bytes = __javaBytes(data);
      const off = offset === undefined ? 0 : Number(offset);
      const len = length === undefined ? bytes.length - off : Number(length);
      const id = __call('android.graphics.decodeByteArray', [bytes, off, len]);
      if (id === null || id === undefined) return null;
      return new __AndroidBitmap(id);
    },
    decodeStream: function (stream) {
      if (!stream) return null;
      const bytes = __androidStreamBytes(stream);
      const id = __call('android.graphics.decodeByteArray', [
        bytes, 0, bytes.length
      ]);
      if (id === null || id === undefined) return null;
      return new __AndroidBitmap(id);
    }
  };
  __AndroidBitmapFactory.Options = function Options() {
    this.inJustDecodeBounds = false;
    this.inSampleSize = 1;
    this.outWidth = -1;
    this.outHeight = -1;
  };

  function __AndroidRect(a, b, c, d) {
    if (!(this instanceof __AndroidRect)) return new __AndroidRect(a, b, c, d);
    if (a instanceof __AndroidRect) {
      this.left = a.left; this.top = a.top;
      this.right = a.right; this.bottom = a.bottom;
    } else if (arguments.length >= 4) {
      this.left = Number(a) || 0;
      this.top = Number(b) || 0;
      this.right = Number(c) || 0;
      this.bottom = Number(d) || 0;
    } else {
      this.left = 0; this.top = 0; this.right = 0; this.bottom = 0;
    }
  }
  __AndroidRect.prototype.getLeft = function () { return this.left; };
  __AndroidRect.prototype.getTop = function () { return this.top; };
  __AndroidRect.prototype.getRight = function () { return this.right; };
  __AndroidRect.prototype.getBottom = function () { return this.bottom; };
  __AndroidRect.prototype.width = function () { return this.right - this.left; };
  __AndroidRect.prototype.height = function () { return this.bottom - this.top; };
  __AndroidRect.prototype.set = function (l, t, r, b) {
    this.left = Number(l) || 0;
    this.top = Number(t) || 0;
    this.right = Number(r) || 0;
    this.bottom = Number(b) || 0;
  };
  __AndroidRect.prototype.setEmpty = function () {
    this.left = 0; this.top = 0; this.right = 0; this.bottom = 0;
  };
  __AndroidRect.prototype.isEmpty = function () {
    return this.left >= this.right || this.top >= this.bottom;
  };
  __AndroidRect.prototype.contains = function (x, y) {
    return Number(x) >= this.left && Number(x) < this.right &&
      Number(y) >= this.top && Number(y) < this.bottom;
  };
  __AndroidRect.prototype.toString = function () {
    return 'Rect(' + this.left + ', ' + this.top + ', ' +
      this.right + ', ' + this.bottom + ')';
  };

  function __AndroidPaint(color) {
    if (!(this instanceof __AndroidPaint)) return new __AndroidPaint(color);
    this._color = arguments.length > 0 ? Number(color) : 4278190080;
    this._alpha = 255;
    this._style = 'FILL';
    this._strokeWidth = 0;
    this._antiAlias = false;
  }
  __AndroidPaint.prototype.setColor = function (color) {
    this._color = Number(color);
  };
  __AndroidPaint.prototype.getColor = function () { return this._color; };
  __AndroidPaint.prototype.setAlpha = function (alpha) {
    this._alpha = Number(alpha) & 255;
  };
  __AndroidPaint.prototype.getAlpha = function () { return this._alpha; };
  __AndroidPaint.prototype.setAntiAlias = function (value) {
    this._antiAlias = Boolean(value);
  };
  __AndroidPaint.prototype.isAntiAlias = function () { return this._antiAlias; };
  __AndroidPaint.prototype.setDither = function (value) {};
  __AndroidPaint.prototype.setFilterBitmap = function (value) {};
  __AndroidPaint.prototype.setStyle = function (style) {
    this._style = String(style);
  };
  __AndroidPaint.prototype.getStyle = function () { return this._style; };
  __AndroidPaint.prototype.setStrokeWidth = function (width) {
    this._strokeWidth = Number(width) || 0;
  };
  __AndroidPaint.prototype.getStrokeWidth = function () {
    return this._strokeWidth;
  };
  __AndroidPaint.prototype.setStrokeCap = function (value) {};
  __AndroidPaint.prototype.setStrokeJoin = function (value) {};
  __AndroidPaint.prototype.setPathEffect = function (value) {};
  __AndroidPaint.prototype.setShader = function (value) {};
  __AndroidPaint.prototype.setXfermode = function (value) {};
  __AndroidPaint.prototype.setColorFilter = function (value) {};
  __AndroidPaint.prototype.clearShadowLayer = function () {};
  __AndroidPaint.prototype.setShadowLayer = function () {};
  __AndroidPaint.prototype.ascent = function () { return 0; };
  __AndroidPaint.prototype.descent = function () { return 0; };

  function __androidRectMap(rect) {
    if (!rect) return null;
    if (rect instanceof __AndroidRect) {
      return {
        left: Number(rect.left),
        top: Number(rect.top),
        right: Number(rect.right),
        bottom: Number(rect.bottom)
      };
    }
    return {
      left: Number(rect.left) || 0,
      top: Number(rect.top) || 0,
      right: Number(rect.right) || 0,
      bottom: Number(rect.bottom) || 0
    };
  }

  function __AndroidCanvas(target) {
    if (!(this instanceof __AndroidCanvas)) return new __AndroidCanvas(target);
    this.__android_bitmap_id__ = target && typeof target === 'object'
      ? target.__android_bitmap_id__ : Number(target);
  }
  __AndroidCanvas.prototype.drawBitmap = function (bitmap, a, b, c) {
    if (!(bitmap instanceof __AndroidBitmap)) return;
    const srcId = bitmap.__android_bitmap_id__;
    if (typeof a === 'number') {
      const left = Number(a) || 0;
      const top = Number(b) || 0;
      const right = left + bitmap.getWidth();
      const bottom = top + bitmap.getHeight();
      __call('android.graphics.drawBitmap', [
        this.__android_bitmap_id__,
        srcId,
        null,
        { left: left, top: top, right: right, bottom: bottom }
      ]);
      return;
    }
    const srcRect = __androidRectMap(a);
    const dstRect = __androidRectMap(b);
    if (!dstRect) return;
    __call('android.graphics.drawBitmap', [
      this.__android_bitmap_id__, srcId, srcRect, dstRect
    ]);
  };
  __AndroidCanvas.prototype.drawColor = function (color) {
    __call('android.graphics.drawColor', [
      this.__android_bitmap_id__, Number(color)
    ]);
  };
  __AndroidCanvas.prototype.drawARGB = function (a, r, g, b) {
    const color = (Number(a) * 16777216) + (Number(r) * 65536) +
      (Number(g) * 256) + Number(b);
    this.drawColor(color);
  };
  __AndroidCanvas.prototype.drawRect = function (rect, paint) {
    const map = __androidRectMap(rect);
    if (!map) return;
    const color = paint && typeof paint.getColor === 'function'
      ? Number(paint.getColor()) : 4278190080;
    __call('android.graphics.drawRect', [
      this.__android_bitmap_id__, map, color
    ]);
  };
  __AndroidCanvas.prototype.save = function () { return 1; };
  __AndroidCanvas.prototype.restore = function () {};
  __AndroidCanvas.prototype.restoreToCount = function (count) {};
  __AndroidCanvas.prototype.translate = function (dx, dy) {};
  __AndroidCanvas.prototype.scale = function (sx, sy) {};
  __AndroidCanvas.prototype.rotate = function (degrees) {};
  __AndroidCanvas.prototype.clipRect = function (rect) { return true; };

  function __biBytesToValue(bytes) {
    let value = 0n;
    for (let i = 0; i < bytes.length; i++) {
      value = (value << 8n) | BigInt(bytes[i] & 255);
    }
    return value;
  }

  function __biParse(text, radix) {
    let source = JString(text).trim();
    let negative = false;
    if (source.charAt(0) === '-') {
      negative = true;
      source = source.substring(1);
    } else if (source.charAt(0) === '+') {
      source = source.substring(1);
    }
    const base = BigInt(radix || 10);
    let value = 0n;
    const digits = '0123456789abcdefghijklmnopqrstuvwxyz';
    for (let i = 0; i < source.length; i++) {
      const digit = digits.indexOf(source.charAt(i).toLowerCase());
      if (digit < 0 || BigInt(digit) >= base) {
        throw new Error('NumberFormatException: ' + source);
      }
      value = value * base + BigInt(digit);
    }
    return negative ? -value : value;
  }

  function __biValueToSignedBytes(value) {
    if (value === 0n) return [0];
    if (value > 0n) {
      let hex = value.toString(16);
      if (hex.length % 2) hex = '0' + hex;
      const result = [];
      for (let i = 0; i < hex.length; i += 2) {
        result.push(parseInt(hex.substring(i, i + 2), 16));
      }
      if (result[0] & 128) result.unshift(0);
      return result;
    }
    let hex = (-value).toString(16);
    if (hex.length % 2) hex = '0' + hex;
    const result = [];
    for (let i = 0; i < hex.length; i += 2) {
      result.push(parseInt(hex.substring(i, i + 2), 16));
    }
    for (let i = 0; i < result.length; i++) {
      result[i] = (~result[i]) & 255;
    }
    let carry = 1;
    for (let i = result.length - 1; i >= 0 && carry; i--) {
      const sum = result[i] + carry;
      result[i] = sum & 255;
      carry = sum >> 8;
    }
    if ((result[0] & 128) === 0) result.unshift(255);
    return result;
  }

  function __JavaBigInteger(value, b, c) {
    if (!(this instanceof __JavaBigInteger)) {
      return new __JavaBigInteger(value, b, c);
    }
    this.__legado_javabiginteger__ = true;
    let inner;
    if (typeof value === 'number') {
      if (typeof b === 'number' && c !== undefined) {
        // new BigInteger(bitLength, certainty, random)
        const random = c;
        const length = Math.max(1, Math.ceil(Number(value) / 8));
        const bytes = random && typeof random.generateSeed === 'function'
          ? random.generateSeed(length)
          : (__callBytes('java.randomBytes', [length]) || []);
        let v = __biBytesToValue(bytes);
        const excess = length * 8 - Number(value);
        if (excess > 0) v >>= BigInt(excess);
        if ((v & 1n) === 0n) v |= 1n;
        inner = v;
      } else if (b && typeof b.generateSeed === 'function') {
        const length = Math.max(1, Math.ceil(Number(value) / 8));
        const bytes = b.generateSeed(length);
        let v = __biBytesToValue(bytes);
        const excess = length * 8 - Number(value);
        if (excess > 0) v >>= BigInt(excess);
        inner = v;
      } else if (typeof b === 'number' || (b && b.__legado_javabiginteger__)) {
        inner = BigInt(value);
      } else {
        inner = BigInt(value);
      }
    } else if (Array.isArray(value) ||
        (value && value.__legado_javalist__)) {
      // BigInteger(byte[]) two's complement
      const bytes = __javaBytes(value);
      let v = __biBytesToValue(bytes);
      if (bytes.length > 0 && (bytes[0] & 128)) {
        const totalBits = BigInt(bytes.length * 8);
        v -= (1n << totalBits);
      }
      inner = v;
    } else if (typeof value === 'number' && typeof b !== 'string') {
      inner = BigInt(value);
    } else if (typeof value === 'number' && Array.isArray(b)) {
      const magnitude = __biBytesToValue(__javaBytes(b));
      inner = value < 0 ? -magnitude : magnitude;
    } else if (typeof value === 'string') {
      inner = __biParse(value, b);
    } else if (typeof value === 'number' && typeof b === 'number' &&
        b >= 2 && b <= 36 && c === undefined) {
      inner = __biParse(String(value), b);
    } else {
      inner = BigInt(value || 0);
    }
    this._v = inner;
    this._decimal = inner.toString(10);
  }

  __JavaBigInteger._from = function (value) {
    const result = Object.create(__JavaBigInteger.prototype);
    result.__legado_javabiginteger__ = true;
    result._v = value;
    result._decimal = value.toString(10);
    return result;
  };

  function __asBigInteger(value) {
    if (value && value.__legado_javabiginteger__) return value;
    if (typeof value === 'bigint') return __JavaBigInteger._from(value);
    return new __JavaBigInteger(value);
  }

  // 修正 BigInteger(int signum, byte[] magnitude) 与单字节数组构造。
  const __BaseBigInteger = __JavaBigInteger;
  // 使用工厂包装以正确处理所有重载。
  function __JavaBigIntegerFactory(value, b, c) {
    if (!(this instanceof __JavaBigIntegerFactory)) {
      return new __JavaBigIntegerFactory(value, b, c);
    }
    let inner;
    if (typeof value === 'number' && Array.isArray(b)) {
      const magnitude = __biBytesToValue(__javaBytes(b));
      inner = value < 0 ? -magnitude : magnitude;
    } else {
      const created = new __BaseBigInteger(value, b, c);
      inner = created._v;
    }
    this.__legado_javabiginteger__ = true;
    this._v = inner;
    this._decimal = inner.toString(10);
  }
  __JavaBigIntegerFactory.prototype = __JavaBigInteger.prototype;
  __JavaBigIntegerFactory._from = __JavaBigInteger._from;
  __JavaBigIntegerFactory.valueOf = function (value) {
    return __JavaBigInteger._from(BigInt(value));
  };
  __JavaBigIntegerFactory.ZERO = __JavaBigInteger._from(0n);
  __JavaBigIntegerFactory.ONE = __JavaBigInteger._from(1n);
  __JavaBigIntegerFactory.TWO = __JavaBigInteger._from(2n);
  __JavaBigIntegerFactory.TEN = __JavaBigInteger._from(10n);

  __JavaBigInteger.prototype.add = function (other) {
    return __JavaBigInteger._from(this._v + __asBigInteger(other)._v);
  };
  __JavaBigInteger.prototype.subtract = function (other) {
    return __JavaBigInteger._from(this._v - __asBigInteger(other)._v);
  };
  __JavaBigInteger.prototype.multiply = function (other) {
    return __JavaBigInteger._from(this._v * __asBigInteger(other)._v);
  };
  __JavaBigInteger.prototype.divide = function (other) {
    return __JavaBigInteger._from(this._v / __asBigInteger(other)._v);
  };
  __JavaBigInteger.prototype.remainder = function (other) {
    return __JavaBigInteger._from(this._v % __asBigInteger(other)._v);
  };
  __JavaBigInteger.prototype.mod = function (other) {
    const modulus = __asBigInteger(other)._v;
    if (modulus <= 0n) throw new Error('ArithmeticException: BigInteger: modulus not positive');
    let result = this._v % modulus;
    if (result < 0n) result += modulus;
    return __JavaBigInteger._from(result);
  };
  __JavaBigInteger.prototype.modPow = function (exponent, modulus) {
    const mod = __asBigInteger(modulus)._v;
    if (mod <= 0n) throw new Error('ArithmeticException: BigInteger: modulus not positive');
    let base = this._v % mod;
    if (base < 0n) base += mod;
    let exp = __asBigInteger(exponent)._v;
    let result = 1n % mod;
    while (exp > 0n) {
      if ((exp & 1n) === 1n) result = (result * base) % mod;
      base = (base * base) % mod;
      exp >>= 1n;
    }
    return __JavaBigInteger._from(result);
  };
  __JavaBigInteger.prototype.pow = function (exponent) {
    return __JavaBigInteger._from(this._v ** BigInt(Number(exponent)));
  };
  __JavaBigInteger.prototype.negate = function () {
    return __JavaBigInteger._from(-this._v);
  };
  __JavaBigInteger.prototype.abs = function () {
    return __JavaBigInteger._from(this._v < 0n ? -this._v : this._v);
  };
  __JavaBigInteger.prototype.signum = function () {
    return this._v === 0n ? 0 : (this._v > 0n ? 1 : -1);
  };
  __JavaBigInteger.prototype.bitLength = function () {
    if (this._v === 0n) return 0;
    if (this._v > 0n) return this._v.toString(2).length;
    return (-this._v - 1n).toString(2).length;
  };
  __JavaBigInteger.prototype.bitCount = function () {
    let value = this._v < 0n ? -this._v : this._v;
    let count = 0;
    while (value > 0n) {
      if ((value & 1n) === 1n) count++;
      value >>= 1n;
    }
    return count;
  };
  __JavaBigInteger.prototype.testBit = function (n) {
    const index = BigInt(Number(n));
    if (index < 0n) throw new Error('ArithmeticException: negative bit index');
    if (this._v >= 0n) return ((this._v >> index) & 1n) === 1n;
    const shifted = ~(((-this._v) - 1n) >> index);
    return (shifted & 1n) === 1n;
  };
  __JavaBigInteger.prototype.setBit = function (n) {
    return __JavaBigInteger._from(this._v | (1n << BigInt(Number(n))));
  };
  __JavaBigInteger.prototype.clearBit = function (n) {
    return __JavaBigInteger._from(this._v & ~(1n << BigInt(Number(n))));
  };
  __JavaBigInteger.prototype.flipBit = function (n) {
    return __JavaBigInteger._from(this._v ^ (1n << BigInt(Number(n))));
  };
  __JavaBigInteger.prototype.shiftLeft = function (n) {
    return __JavaBigInteger._from(this._v << BigInt(Number(n)));
  };
  __JavaBigInteger.prototype.shiftRight = function (n) {
    return __JavaBigInteger._from(this._v >> BigInt(Number(n)));
  };
  __JavaBigInteger.prototype.and = function (other) {
    return __JavaBigInteger._from(this._v & __asBigInteger(other)._v);
  };
  __JavaBigInteger.prototype.or = function (other) {
    return __JavaBigInteger._from(this._v | __asBigInteger(other)._v);
  };
  __JavaBigInteger.prototype.xor = function (other) {
    return __JavaBigInteger._from(this._v ^ __asBigInteger(other)._v);
  };
  __JavaBigInteger.prototype.not = function () {
    return __JavaBigInteger._from(~this._v);
  };
  __JavaBigInteger.prototype.min = function (other) {
    const value = __asBigInteger(other)._v;
    return __JavaBigInteger._from(this._v < value ? this._v : value);
  };
  __JavaBigInteger.prototype.max = function (other) {
    const value = __asBigInteger(other)._v;
    return __JavaBigInteger._from(this._v > value ? this._v : value);
  };
  __JavaBigInteger.prototype.compareTo = function (other) {
    const value = __asBigInteger(other)._v;
    return this._v < value ? -1 : (this._v > value ? 1 : 0);
  };
  __JavaBigInteger.prototype.equals = function (other) {
    return !!(other && other.__legado_javabiginteger__ && other._v === this._v);
  };
  __JavaBigInteger.prototype.toString = function (radix) {
    return this._v.toString(radix === undefined ? 10 : Number(radix));
  };
  __JavaBigInteger.prototype.valueOf = function () { return this._decimal; };
  __JavaBigInteger.prototype.toByteArray = function () {
    return __biValueToSignedBytes(this._v);
  };
  __JavaBigInteger.prototype.intValue = function () {
    return Number(BigInt.asIntN(32, this._v));
  };
  __JavaBigInteger.prototype.longValue = function () {
    return Number(BigInt.asIntN(64, this._v));
  };
  __JavaBigInteger.prototype.byteValue = function () {
    return Number(BigInt.asIntN(8, this._v));
  };
  __JavaBigInteger.prototype.doubleValue = function () { return Number(this._v); };
  __JavaBigInteger.prototype.floatValue = function () { return Number(this._v); };
  __JavaBigInteger.prototype.toJSON = function () { return this._decimal; };

  // ---------------------------------------------------------------------------
  // java.security / javax.crypto
  // ---------------------------------------------------------------------------

  function __JavaMessageDigest(algorithm) {
    if (!(this instanceof __JavaMessageDigest)) {
      return new __JavaMessageDigest(algorithm);
    }
    this._algorithm = JString(algorithm);
    this._data = [];
  }
  __JavaMessageDigest.getInstance = function (algorithm) {
    return new __JavaMessageDigest(algorithm);
  };
  __JavaMessageDigest.prototype.update = function (data) {
    const bytes = __javaBytes(data);
    for (let i = 0; i < bytes.length; i++) this._data.push(bytes[i]);
  };
  __JavaMessageDigest.prototype.digest = function (data) {
    let bytes = this._data;
    if (data !== undefined) {
      bytes = bytes.concat(__javaBytes(data));
    }
    const result = __callBytes('java.digestBytes', [this._algorithm, bytes]);
    this._data = [];
    return result;
  };
  __JavaMessageDigest.prototype.reset = function () { this._data = []; };
  __JavaMessageDigest.prototype.getAlgorithm = function () { return this._algorithm; };

  function __JavaSecureRandom() {
    if (!(this instanceof __JavaSecureRandom)) return new __JavaSecureRandom();
  }
  __JavaSecureRandom.prototype.nextBytes = function (target) {
    if (!target) return;
    const bytes = __callBytes('java.randomBytes', [target.length]);
    for (let i = 0; i < target.length; i++) {
      target[i] = bytes[i] & 255;
    }
  };
  __JavaSecureRandom.prototype.generateSeed = function (count) {
    return __callBytes('java.randomBytes', [Number(count) || 0]) || [];
  };
  __JavaSecureRandom.prototype.nextInt = function (bound) {
    const bytes = __callBytes('java.randomBytes', [4]) || [0, 0, 0, 0];
    let value = ((bytes[0] << 24) | (bytes[1] << 16) | (bytes[2] << 8) | bytes[3]) >>> 0;
    if (bound === undefined) return value | 0;
    return value % Math.max(1, Number(bound));
  };
  __JavaSecureRandom.prototype.nextLong = function () {
    const bytes = __callBytes('java.randomBytes', [8]) || [];
    let value = 0;
    for (let i = 0; i < 8; i++) value = value * 256 + (bytes[i] & 255);
    return value;
  };

  function __JavaSecretKeySpec(key, algorithm) {
    if (!(this instanceof __JavaSecretKeySpec)) {
      return new __JavaSecretKeySpec(key, algorithm);
    }
    this.__legado_javaspec__ = true;
    this._key = __javaBytes(key);
    this._algorithm = JString(algorithm || '');
  }
  __JavaSecretKeySpec.prototype.getEncoded = function () { return this._key.slice(); };
  __JavaSecretKeySpec.prototype.getAlgorithm = function () { return this._algorithm; };
  __JavaSecretKeySpec.prototype.getFormat = function () { return 'RAW'; };

  function __JavaIvParameterSpec(iv, offset, length) {
    if (!(this instanceof __JavaIvParameterSpec)) {
      return new __JavaIvParameterSpec(iv, offset, length);
    }
    this.__legado_javaspec__ = true;
    let bytes = __javaBytes(iv);
    if (offset !== undefined) {
      const start = Number(offset);
      const count = length === undefined ? bytes.length - start : Number(length);
      bytes = bytes.slice(start, start + count);
    }
    this._iv = bytes;
  }
  __JavaIvParameterSpec.prototype.getIV = function () { return this._iv.slice(); };

  function __JavaGCMParameterSpec(tagLength, iv) {
    if (!(this instanceof __JavaGCMParameterSpec)) {
      return new __JavaGCMParameterSpec(tagLength, iv);
    }
    this.__legado_javaspec__ = true;
    this._tagLength = Number(tagLength);
    this._iv = __javaBytes(iv);
  }
  __JavaGCMParameterSpec.prototype.getIV = function () { return this._iv.slice(); };
  __JavaGCMParameterSpec.prototype.getTLen = function () { return this._tagLength; };

  function __JavaCipher() {
    this._transformation = '';
    this._key = null;
    this._iv = null;
    this._tagBits = 128;
    this._aad = null;
    this._mode = null;
    this._buffer = [];
  }
  __JavaCipher.getInstance = function (transformation) {
    const cipher = new __JavaCipher();
    cipher._transformation = JString(transformation);
    return cipher;
  };
  __JavaCipher.prototype.init = function (mode, key, a, b) {
    this._mode = Number(mode);
    this._key = key && key._key ? __javaBytes(key._key) : __javaBytes(key);
    this._iv = null;
    this._tagBits = 128;
    this._aad = null;
    const extra = [];
    for (let i = 2; i < arguments.length; i++) {
      if (arguments[i] !== undefined && arguments[i] !== null) {
        extra.push(arguments[i]);
      }
    }
    for (let i = 0; i < extra.length; i++) {
      const item = extra[i];
      if (item && item.__legado_javaspec__) {
        if (item._iv !== undefined) this._iv = item._iv.slice();
        if (item._tagLength !== undefined) this._tagBits = item._tagLength;
      } else if (Array.isArray(item)) {
        this._iv = __javaBytes(item);
      }
    }
    this._buffer = [];
    return this;
  };
  __JavaCipher.prototype.update = function (data) {
    const bytes = __javaBytes(data);
    for (let i = 0; i < bytes.length; i++) this._buffer.push(bytes[i]);
    return [];
  };
  __JavaCipher.prototype.doFinal = function (data) {
    let input = this._buffer;
    if (data !== undefined) {
      input = input.concat(__javaBytes(data));
    }
    this._buffer = [];
    const encrypt = this._mode === 1 || this._mode === 3;
    const result = __callBytes('java.cipher', [
      this._transformation,
      encrypt,
      this._key || [],
      this._iv,
      input,
      this._tagBits,
      this._aad
    ]);
    return result || [];
  };
  __JavaCipher.prototype.getIV = function () {
    return this._iv ? this._iv.slice() : null;
  };
  __JavaCipher.prototype.getBlockSize = function () {
    const upper = this._transformation.toUpperCase();
    if (upper.indexOf('AES') === 0) return 16;
    if (upper.indexOf('DESEDE') === 0 || upper.indexOf('TRIPLEDES') === 0 ||
        upper.indexOf('3DES') === 0) return 8;
    if (upper.indexOf('DES') === 0) return 8;
    return 16;
  };
  __JavaCipher.prototype.getAlgorithm = function () {
    return this._transformation.split('/')[0];
  };
  __JavaCipher.ENCRYPT_MODE = 1;
  __JavaCipher.DECRYPT_MODE = 2;
  __JavaCipher.WRAP_MODE = 3;
  __JavaCipher.UNWRAP_MODE = 4;
  __JavaCipher.PUBLIC_KEY = 1;
  __JavaCipher.PRIVATE_KEY = 2;
  __JavaCipher.SECRET_KEY = 3;

  function __JavaMac(algorithm) {
    if (!(this instanceof __JavaMac)) return new __JavaMac(algorithm);
    this._algorithm = JString(algorithm);
    this._key = null;
    this._data = [];
  }
  __JavaMac.getInstance = function (algorithm) {
    return new __JavaMac(algorithm);
  };
  __JavaMac.prototype.init = function (key) {
    this._key = key && key._key ? __javaBytes(key._key) : __javaBytes(key);
    this._data = [];
    return this;
  };
  __JavaMac.prototype.update = function (data) {
    const bytes = __javaBytes(data);
    for (let i = 0; i < bytes.length; i++) this._data.push(bytes[i]);
  };
  __JavaMac.prototype.doFinal = function (data) {
    let bytes = this._data;
    if (data !== undefined) {
      bytes = bytes.concat(__javaBytes(data));
    }
    const result = __callBytes('java.hmacBytes', [
      this._algorithm,
      this._key || [],
      bytes
    ]);
    this._data = [];
    return result || [];
  };
  __JavaMac.prototype.getMacLength = function () { return 32; };
  __JavaMac.prototype.getAlgorithm = function () { return this._algorithm; };

  // ---------------------------------------------------------------------------
  // java.net.URLEncoder / URLDecoder / URL
  // ---------------------------------------------------------------------------

  const __JavaUrlEncoder = {
    encode: function (value, encoding) {
      return JString(__call('java.encodeURI', [
        value && value.__legado_javastring__ ? value._value : JString(value),
        __charsetName(encoding)
      ]) || '');
    }
  };
  const __JavaUrlDecoder = {
    decode: function (value, encoding) {
      const text = JString(value).replace(/\+/g, ' ');
      try {
        return decodeURIComponent(text);
      } catch (e) {
        return text;
      }
    }
  };
  function __JavaURL(url) {
    if (!(this instanceof __JavaURL)) return new __JavaURL(url);
    this._url = JString(url);
    this._parsed = null;
  }
  __JavaURL.prototype._ensure = function () {
    if (this._parsed) return;
    try {
      const parsed = new URL(this._url);
      this._parsed = parsed;
    } catch (e) {
      const match = this._url.match(/^([a-zA-Z][a-zA-Z0-9+.-]*):\/\/([^\/?#:]+)(?::(\d+))?([^?#]*)(\?[^#]*)?(#.*)?$/);
      const scheme = match ? match[1] : '';
      const host = match ? match[2] : '';
      const port = match && match[3] ? match[3] : '';
      const path = match ? (match[4] || '/') : this._url;
      this._parsed = {
        protocol: scheme,
        hostname: host,
        host: host,
        port: port,
        pathname: path,
        search: match && match[5] ? match[5] : '',
        hash: match && match[6] ? match[6] : ''
      };
    }
  };
  __JavaURL.prototype.getProtocol = function () { this._ensure(); return this._parsed.protocol.replace(/:$/, ''); };
  __JavaURL.prototype.getHost = function () { this._ensure(); return this._parsed.hostname; };
  __JavaURL.prototype.getPort = function () { this._ensure(); return this._parsed.port ? Number(this._parsed.port) : -1; };
  __JavaURL.prototype.getDefaultPort = function () {
    const protocol = this.getProtocol().toLowerCase();
    if (protocol === 'https') return 443;
    if (protocol === 'http') return 80;
    return -1;
  };
  __JavaURL.prototype.getPath = function () { this._ensure(); return this._parsed.pathname || '/'; };
  __JavaURL.prototype.getFile = function () { return this.getPath() + (this._parsed.search || ''); };
  __JavaURL.prototype.getQuery = function () { this._ensure(); return this._parsed.search ? this._parsed.search.substring(1) : null; };
  __JavaURL.prototype.getRef = function () { this._ensure(); return this._parsed.hash ? this._parsed.hash.substring(1) : null; };
  __JavaURL.prototype.toString = function () { return this._url; };
  __JavaURL.prototype.toExternalForm = function () { return this._url; };
  __JavaURL.prototype.openConnection = function () {
    return new __JavaURLConnection(this._url);
  };
  __JavaURL.prototype.openStream = function () {
    return this.openConnection().getInputStream();
  };

  // ---------------------------------------------------------------------------
  // Legado 宿主兼容扩展：StrResponse / okio.Buffer / AsymmetricCrypto / java 增强
  // ---------------------------------------------------------------------------

  function __jsBytesToHex(bytes) {
    let out = '';
    for (let i = 0; i < bytes.length; i++) {
      const value = Number(bytes[i]) & 255;
      out += (value < 16 ? '0' : '') + value.toString(16);
    }
    return out;
  }

  function __hexToJsBytes(hex) {
    const text = JString(hex).replace(/\s+/g, '');
    const out = [];
    for (let i = 0; i + 1 < text.length; i += 2) {
      out.push(parseInt(text.substring(i, i + 2), 16) & 255);
    }
    return out;
  }

  function __rsaKeyBytes(value) {
    if (value === null || value === undefined) return [];
    if (typeof value === 'string') {
      const trimmed = value.trim();
      if (trimmed.indexOf('-----BEGIN') === 0) {
        return __rawStrToBytes(trimmed, 'UTF-8');
      }
      const compact = trimmed.replace(/\s+/g, '');
      if (compact && /^[A-Za-z0-9+/=_-]+$/.test(compact)) {
        return __callBytes('java.base64DecodeToByteArray', [compact]);
      }
      return __rawStrToBytes(trimmed, 'UTF-8');
    }
    if (value && value.__legado_javastring__) {
      return __rsaKeyBytes(value._value);
    }
    return __javaBytes(value);
  }

  function __JavaAsymmetricCrypto(transformation) {
    if (!(this instanceof __JavaAsymmetricCrypto)) {
      return new __JavaAsymmetricCrypto(transformation);
    }
    this._transformation = transformation === null || transformation === undefined
      ? 'RSA/ECB/PKCS1Padding' : JString(transformation);
    this._privateKey = [];
    this._publicKey = [];
  }
  __JavaAsymmetricCrypto.prototype.setPrivateKey = function (key) {
    this._privateKey = __rsaKeyBytes(key);
    return this;
  };
  __JavaAsymmetricCrypto.prototype.setPublicKey = function (key) {
    this._publicKey = __rsaKeyBytes(key);
    return this;
  };
  __JavaAsymmetricCrypto.prototype._selectKey = function (encrypt) {
    if (encrypt) {
      return this._publicKey.length ? this._publicKey : this._privateKey;
    }
    return this._privateKey.length ? this._privateKey : this._publicKey;
  };
  __JavaAsymmetricCrypto.prototype._transform = function (encrypt, input) {
    return __callBytes('java.rsa', [
      this._transformation,
      !!encrypt,
      this._selectKey(encrypt),
      input
    ]);
  };
  __JavaAsymmetricCrypto.prototype.encrypt = function (data) {
    return this._transform(true, __javaBytes(data));
  };
  __JavaAsymmetricCrypto.prototype.encryptBase64 = function (data) {
    const bytes = this.encrypt(data);
    return JString(__call('java.base64EncodeBytes', [bytes, 2]) || '');
  };
  __JavaAsymmetricCrypto.prototype.encryptHex = function (data) {
    return __jsBytesToHex(this.encrypt(data));
  };
  __JavaAsymmetricCrypto.prototype.decrypt = function (data) {
    let input;
    if (data && data.__legado_javastring__) data = data._value;
    if (typeof data === 'string') {
      input = __callBytes('java.base64DecodeToByteArray', [
        data.trim().replace(/\s+/g, '')
      ]);
    } else {
      input = __javaBytes(data);
    }
    return this._transform(false, input);
  };
  __JavaAsymmetricCrypto.prototype.decryptStr = function (data, second) {
    if (data && data.__legado_javastring__) data = data._value;
    let input;
    if (typeof data === 'string') {
      const trimmed = data.trim();
      if (second === true) {
        input = __hexToJsBytes(trimmed);
      } else if (second === false) {
        input = __callBytes('java.base64DecodeToByteArray', [
          trimmed.replace(/\s+/g, '')
        ]);
      } else if (trimmed.length % 2 === 0 && /^[0-9a-fA-F]+$/.test(trimmed)) {
        input = __hexToJsBytes(trimmed);
      } else {
        input = __callBytes('java.base64DecodeToByteArray', [
          trimmed.replace(/\s+/g, '')
        ]);
      }
    } else {
      input = __javaBytes(data);
    }
    const output = this._transform(false, input);
    return JString(__call('java.bytesToStr', [output, 'UTF-8']) || '');
  };

  function __OkioBuffer() {
    if (!(this instanceof __OkioBuffer)) return new __OkioBuffer();
    this._bytes = [];
  }
  __OkioBuffer.prototype.write = function (data) {
    const bytes = __javaBytes(data);
    for (let i = 0; i < bytes.length; i++) {
      this._bytes.push(bytes[i] & 255);
    }
    return this;
  };
  __OkioBuffer.prototype.writeUtf8 = function (text) {
    const bytes = __rawStrToBytes(
      text === null || text === undefined ? '' : JString(text),
      'UTF-8'
    );
    for (let i = 0; i < bytes.length; i++) {
      this._bytes.push(bytes[i] & 255);
    }
    return this;
  };
  __OkioBuffer.prototype.writeByte = function (value) {
    this._bytes.push(Number(value) & 255);
    return this;
  };
  __OkioBuffer.prototype.readByteArray = function () {
    const result = this._bytes.slice();
    this._bytes = [];
    return result;
  };
  __OkioBuffer.prototype.readUtf8 = function () {
    const text = JString(__call('java.bytesToStr', [this._bytes, 'UTF-8']) || '');
    this._bytes = [];
    return text;
  };
  __OkioBuffer.prototype.size = function () { return this._bytes.length; };
  __OkioBuffer.prototype.clear = function () {
    this._bytes = [];
    return this;
  };
  __OkioBuffer.prototype.close = function () { return undefined; };
  __OkioBuffer.prototype.toString = function () {
    return JString(__call('java.bytesToStr', [this._bytes, 'UTF-8']) || '');
  };

  function __LegadoStrResponse(url, body, a, b) {
    let statusCode = 200;
    let headers = {};
    let message = '';
    if (typeof a === 'number') statusCode = a;
    else if (a && typeof a === 'object') headers = a;
    if (typeof b === 'number') statusCode = b;
    else if (b && typeof b === 'object') headers = b;
    else if (typeof a === 'string') message = a;
    if (headers && typeof headers === 'object' &&
        typeof headers.toJSON === 'function') {
      try { headers = headers.toJSON(); } catch (_) {}
    }
    const data = {
      url: url === null || url === undefined ? '' : JString(url),
      body: body === null || body === undefined ? '' : JString(body),
      statusCode: statusCode,
      message: message,
      headers: headers,
      callTimeMs: 0,
      cookies: {}
    };
    if (typeof globalThis.__legado_wrap_response__ === 'function') {
      return globalThis.__legado_wrap_response__(data);
    }
    return data;
  }

  function __makeJavaHeaderMap(raw) {
    const map = {};
    if (raw && typeof raw === 'object') {
      for (const key in raw) {
        if (Object.prototype.hasOwnProperty.call(raw, key) &&
            raw[key] !== null && raw[key] !== undefined) {
          map[key] = JString(raw[key]);
        }
      }
    }
    function own(key) {
      return Object.prototype.hasOwnProperty.call(map, key);
    }
    const wrapper = {
      get: function (key) {
        const k = JString(key);
        return own(k) ? map[k] : null;
      },
      put: function (key, value) {
        const k = JString(key);
        const v = value === null || value === undefined ? '' : JString(value);
        if (v === '') {
          delete map[k];
        } else {
          map[k] = v;
        }
        try { __call('java.putHeader', [k, v]); } catch (_) {}
        return null;
      },
      remove: function (key) {
        const k = JString(key);
        delete map[k];
        try { __call('java.putHeader', [k, '']); } catch (_) {}
        return null;
      },
      containsKey: function (key) { return own(JString(key)); },
      size: function () { return Object.keys(map).length; },
      isEmpty: function () { return Object.keys(map).length === 0; },
      keySet: function () { return Object.keys(map); },
      values: function () {
        return Object.keys(map).map(function (key) { return map[key]; });
      },
      entrySet: function () {
        return Object.keys(map).map(function (key) {
          return {
            getKey: function () { return key; },
            getValue: function () { return map[key]; },
            value: map[key]
          };
        });
      },
      forEach: function (callback) {
        const keys = Object.keys(map);
        for (let i = 0; i < keys.length; i++) {
          callback(keys[i], map[keys[i]]);
        }
      },
      toString: function () {
        return Object.keys(map).map(function (key) {
          return JString(key) + '=' + JString(map[key]);
        }).join('\n');
      },
      toJSON: function () {
        const copy = {};
        for (const key in map) {
          if (own(key)) copy[key] = map[key];
        }
        return copy;
      }
    };
    return wrapper;
  }

  function __makeJavaCookieStore() {
    return {
      getCookie: function (url) {
        return JString(__call('cookie.getCookie', [JString(url)]) || '');
      },
      getCookieString: function (url) {
        return JString(__call('cookie.getCookie', [JString(url)]) || '');
      },
      getKey: function (url, key) {
        return JString(__call('cookie.getKey', [JString(url), JString(key)]) || '');
      },
      getCookies: function (url) {
        const raw = JString(__call('cookie.getCookie', [JString(url)]) || '');
        if (!raw) return [];
        return raw.split(';').map(function (pair) {
          const text = pair.trim();
          if (!text) return null;
          const index = text.indexOf('=');
          const name = index >= 0 ? text.substring(0, index).trim() : text;
          const value = index >= 0 ? text.substring(index + 1).trim() : '';
          return {
            name: name,
            value: value,
            getName: function () { return name; },
            getValue: function () { return value; },
            toString: function () { return name + '=' + value; }
          };
        }).filter(function (item) { return item !== null; });
      },
      setCookie: function (url, cookie) {
        __call('cookie.setCookie', [JString(url), JString(cookie)]);
        return undefined;
      },
      addCookie: function (url, cookie) {
        __call('cookie.setCookie', [JString(url), JString(cookie)]);
        return undefined;
      },
      replaceCookie: function (url, cookie) {
        __call('cookie.replaceCookie', [JString(url), JString(cookie)]);
        return undefined;
      },
      removeCookie: function (url) {
        __call('cookie.removeCookie', [JString(url)]);
        return undefined;
      },
      clear: function (url) {
        if (url) __call('cookie.removeCookie', [JString(url)]);
        return undefined;
      }
    };
  }

  function __emptyResponseData(url) {
    return {
      url: url === null || url === undefined ? '' : JString(url),
      body: '',
      statusCode: 0,
      message: '',
      headers: {},
      callTimeMs: 0,
      cookies: {}
    };
  }

  const __javaExtensions = {
    createAsymmetricCrypto: function (transformation) {
      return new __JavaAsymmetricCrypto(transformation);
    },
    getHeaderMap: function () {
      return __makeJavaHeaderMap(__call('java.getHeaderMap', []));
    },
    getCookieStore: function () {
      return __makeJavaCookieStore();
    },
    getStrResponse: function (...args) {
      const rawUrl = args.length > 0 && args[0] !== null && args[0] !== undefined
        ? JString(args[0]).trim() : '';
      if (!rawUrl) {
        const current = globalThis.result;
        if (current !== null && current !== undefined) return current;
        if (typeof globalThis.__legado_wrap_response__ === 'function') {
          return globalThis.__legado_wrap_response__(__emptyResponseData(''));
        }
        return __emptyResponseData('');
      }
      const data = __call('java.getStrResponse', args);
      if (data && data.__legado_response__ === true) return data;
      if (typeof globalThis.__legado_wrap_response__ === 'function') {
        return globalThis.__legado_wrap_response__(data);
      }
      return data;
    },
    startBrowserAwait: function (...args) {
      const data = __call('java.startBrowserAwait', args);
      if (data && data.__legado_response__ === true) return data;
      if (typeof globalThis.__legado_wrap_response__ === 'function') {
        return globalThis.__legado_wrap_response__(data);
      }
      return data;
    }
  };

  if (globalThis.java && !globalThis.__legado_java_extended__) {
    globalThis.__legado_java_extended__ = true;
    const __javaBase = globalThis.java;
    globalThis.java = new Proxy(__javaBase, {
      get: function (target, prop) {
        if (typeof prop === 'symbol') return target[prop];
        if (Object.prototype.hasOwnProperty.call(__javaExtensions, String(prop))) {
          return __javaExtensions[String(prop)];
        }
        return target[prop];
      }
    });
  }

  // ---------------------------------------------------------------------------
  // java.nio.ByteBuffer
  // ---------------------------------------------------------------------------

  function __JavaByteBuffer(capacity) {
    if (!(this instanceof __JavaByteBuffer)) {
      return new __JavaByteBuffer(capacity);
    }
    const size = Math.max(0, Number(capacity) || 0);
    this._bytes = new Array(size);
    for (let i = 0; i < size; i++) this._bytes[i] = 0;
    this._pos = 0;
  }
  __JavaByteBuffer.allocate = function (capacity) {
    return new __JavaByteBuffer(capacity);
  };
  __JavaByteBuffer.allocateDirect = function (capacity) {
    return new __JavaByteBuffer(capacity);
  };
  __JavaByteBuffer.wrap = function (data, offset, length) {
    const bytes = __javaBytes(data);
    const start = offset === undefined ? 0 : Number(offset);
    const count = length === undefined ? bytes.length - start : Number(length);
    const buffer = new __JavaByteBuffer(0);
    buffer._bytes = bytes.slice(start, start + count);
    buffer._pos = 0;
    return buffer;
  };
  __JavaByteBuffer.prototype._ensure = function (needed) {
    while (this._bytes.length < needed) this._bytes.push(0);
  };
  __JavaByteBuffer.prototype.put = function (value, offset, length) {
    if (value && typeof value === 'object' &&
        typeof value.length === 'number') {
      const bytes = __javaBytes(value);
      const start = offset === undefined ? 0 : Number(offset);
      const count = length === undefined ? bytes.length - start : Number(length);
      this._ensure(this._pos + count);
      for (let i = 0; i < count; i++) {
        this._bytes[this._pos++] = bytes[start + i] & 255;
      }
      return this;
    }
    this._ensure(this._pos + 1);
    this._bytes[this._pos++] = Number(value) & 255;
    return this;
  };
  __JavaByteBuffer.prototype.putInt = function (value) {
    const v = Number(value) >>> 0;
    this._ensure(this._pos + 4);
    this._bytes[this._pos++] = (v >>> 24) & 255;
    this._bytes[this._pos++] = (v >>> 16) & 255;
    this._bytes[this._pos++] = (v >>> 8) & 255;
    this._bytes[this._pos++] = v & 255;
    return this;
  };
  __JavaByteBuffer.prototype.putIntAt = function (index, value) {
    const v = Number(value) >>> 0;
    const at = Number(index);
    this._ensure(at + 4);
    this._bytes[at] = (v >>> 24) & 255;
    this._bytes[at + 1] = (v >>> 16) & 255;
    this._bytes[at + 2] = (v >>> 8) & 255;
    this._bytes[at + 3] = v & 255;
    return this;
  };
  __JavaByteBuffer.prototype.putShort = function (value) {
    const v = Number(value) & 0xffff;
    this._ensure(this._pos + 2);
    this._bytes[this._pos++] = (v >>> 8) & 255;
    this._bytes[this._pos++] = v & 255;
    return this;
  };
  __JavaByteBuffer.prototype.putLong = function (value) {
    let v = BigInt(value);
    const bytes = new Array(8);
    for (let i = 7; i >= 0; i--) {
      bytes[i] = Number(v & 255n);
      v >>= 8n;
    }
    this._ensure(this._pos + 8);
    for (let i = 0; i < 8; i++) this._bytes[this._pos++] = bytes[i];
    return this;
  };
  __JavaByteBuffer.prototype.putDouble = function (value) {
    return this.putLong(BigInt(Math.trunc(Number(value))));
  };
  __JavaByteBuffer.prototype.get = function (index) {
    const at = index === undefined ? this._pos++ : Number(index);
    return this._bytes[at] === undefined ? 0 : this._bytes[at] & 255;
  };
  __JavaByteBuffer.prototype.getInt = function (index) {
    const at = index === undefined ? this._pos : Number(index);
    if (index === undefined) this._pos += 4;
    const b = this._bytes;
    const v = (((b[at] || 0) & 255) << 24) |
      (((b[at + 1] || 0) & 255) << 16) |
      (((b[at + 2] || 0) & 255) << 8) |
      ((b[at + 3] || 0) & 255);
    return v | 0;
  };
  __JavaByteBuffer.prototype.array = function () {
    return this._bytes.slice();
  };
  __JavaByteBuffer.prototype.arrayOffset = function () { return 0; };
  __JavaByteBuffer.prototype.capacity = function () { return this._bytes.length; };
  __JavaByteBuffer.prototype.limit = function () { return this._bytes.length; };
  __JavaByteBuffer.prototype.position = function (value) {
    if (value === undefined) return this._pos;
    this._pos = Number(value) || 0;
    return this;
  };
  __JavaByteBuffer.prototype.rewind = function () { this._pos = 0; return this; };
  __JavaByteBuffer.prototype.flip = function () { this._pos = 0; return this; };
  __JavaByteBuffer.prototype.clear = function () { this._pos = 0; return this; };
  __JavaByteBuffer.prototype.remaining = function () {
    return Math.max(0, this._bytes.length - this._pos);
  };
  __JavaByteBuffer.prototype.hasRemaining = function () {
    return this._pos < this._bytes.length;
  };
  __JavaByteBuffer.prototype.getBytes = function (target, offset, length) {
    const out = __javaBytes(target);
    const start = offset === undefined ? this._pos : Number(offset);
    const count = length === undefined ? out.length - start : Number(length);
    for (let i = 0; i < count && this._pos + i < this._bytes.length; i++) {
      out[start + i] = this._bytes[this._pos + i] & 255;
    }
    this._pos += count;
  };
  __JavaByteBuffer.prototype.order = function () { return this; };

  // ---------------------------------------------------------------------------
  // Hutool HexUtil / DigestUtil / concurrent LockSupport
  // ---------------------------------------------------------------------------

  function __hutoolBytes(value) {
    if (typeof value === 'string' ||
        (value && value.__legado_javastring__)) {
      return __rawStrToBytes(value, 'UTF-8');
    }
    return __javaBytes(value);
  }

  const __HutoolHexUtil = {
    encodeHex: function (value) {
      return __jsBytesToHex(__hutoolBytes(value));
    },
    encodeHexStr: function (value, lowercase) {
      const hex = __jsBytesToHex(__hutoolBytes(value));
      return lowercase === false ? hex.toUpperCase() : hex;
    },
    encodeHexStrLower: function (value) {
      return __jsBytesToHex(__hutoolBytes(value));
    },
    encodeHexStrUpper: function (value) {
      return __jsBytesToHex(__hutoolBytes(value)).toUpperCase();
    },
    decodeHex: function (value) {
      return __hexToJsBytes(JString(value));
    },
    decodeHexStr: function (value, charset) {
      const bytes = __hexToJsBytes(JString(value));
      return JString(__call('java.bytesToStr', [
        bytes,
        charset === undefined || charset === null
          ? 'UTF-8' : __charsetName(charset)
      ]) || '');
    },
    isHexNumber: function (value) {
      const text = JString(value).replace(/\s+/g, '');
      return text.length > 0 && text.length % 2 === 0 &&
        /^[0-9a-fA-F]+$/.test(text);
    }
  };

  function __hutoolDigestBytes(algorithm, value) {
    const result = __callBytes('java.digestBytes', [
      algorithm,
      __hutoolBytes(value)
    ]) || [];
    return __jsBytesToHex(result);
  }

  const __HutoolDigestUtil = {
    md5Hex: function (value) {
      return __hutoolDigestBytes('MD5', value);
    },
    md5Hex16: function (value) {
      return __hutoolDigestBytes('MD5', value).substring(8, 24);
    },
    sha1Hex: function (value) {
      return __hutoolDigestBytes('SHA-1', value);
    },
    sha256Hex: function (value) {
      return __hutoolDigestBytes('SHA-256', value);
    },
    sha384Hex: function (value) {
      return __hutoolDigestBytes('SHA-384', value);
    },
    sha512Hex: function (value) {
      return __hutoolDigestBytes('SHA-512', value);
    }
  };

  const __JavaLockSupport = {
    park: function () { return null; },
    parkNanos: function () { return null; },
    parkUntil: function () { return null; },
    parkBlockNanos: function () { return null; },
    unpark: function () { return null; }
  };

  // ---------------------------------------------------------------------------
  // com.jayway.jsonpath.JsonPath
  // ---------------------------------------------------------------------------

  const __JaywayJsonPath = {
    read: function (json, path) {
      let input = json;
      if (input && input.__legado_javastring__) input = input._value;
      if (typeof input !== 'string') {
        try {
          input = JSON.stringify(input);
        } catch (_) {
          input = JString(input);
        }
      }
      return __call('java.jsonPath', [input, JString(path)]);
    }
  };

  // ---------------------------------------------------------------------------
  // io.legado.app.model.analyzeRule.AnalyzeRule
  // ---------------------------------------------------------------------------

  function __LegadoAnalyzeRule(content) {
    if (!(this instanceof __LegadoAnalyzeRule)) {
      return new __LegadoAnalyzeRule(content);
    }
    this._hasContent = arguments.length > 0 && content !== undefined;
    this._content = content;
    this._baseUrl = '';
  }
  __LegadoAnalyzeRule.prototype.setContent = function (content, baseUrl) {
    this._content = content;
    this._hasContent = true;
    if (baseUrl !== undefined && baseUrl !== null) {
      this._baseUrl = JString(baseUrl);
    }
    return this;
  };
  __LegadoAnalyzeRule.prototype.setBaseUrl = function (baseUrl) {
    this._baseUrl = JString(baseUrl);
    return this;
  };
  __LegadoAnalyzeRule.prototype.setJsBinding = function () { return this; };
  __LegadoAnalyzeRule.prototype._contentArg = function (argumentCount, content) {
    if (argumentCount >= 2 && content !== undefined) return content;
    if (this._hasContent) return this._content;
    return undefined;
  };
  __LegadoAnalyzeRule.prototype.getString = function (rule, content) {
    const value = this._contentArg(arguments.length, content);
    const args = value === undefined ? [JString(rule)] : [JString(rule), value];
    return JString(__call('java.getString', args) || '');
  };
  __LegadoAnalyzeRule.prototype.getStringList = function (rule, content) {
    const value = this._contentArg(arguments.length, content);
    const args = value === undefined ? [JString(rule)] : [JString(rule), value];
    return __call('java.getStringList', args);
  };
  __LegadoAnalyzeRule.prototype.getElement = function (rule, content) {
    const value = this._contentArg(arguments.length, content);
    const args = value === undefined ? [JString(rule)] : [JString(rule), value];
    return __call('java.getElement', args);
  };
  __LegadoAnalyzeRule.prototype.getElements = function (rule, content) {
    const value = this._contentArg(arguments.length, content);
    const args = value === undefined ? [JString(rule)] : [JString(rule), value];
    return __call('java.getElements', args);
  };
  __LegadoAnalyzeRule.prototype.get = function (rule, content) {
    return this.getString(rule, content);
  };

  // ---------------------------------------------------------------------------
  // java.net.URLConnection / okhttp3 最小兼容（走宿主请求重放）
  // ---------------------------------------------------------------------------

  function __headerValueList(rawHeaders, name) {
    const lower = JString(name).toLowerCase();
    if (lower === 'content-encoding') return [];
    const values = [];
    if (rawHeaders && typeof rawHeaders === 'object') {
      for (const key in rawHeaders) {
        if (!Object.prototype.hasOwnProperty.call(rawHeaders, key)) continue;
        if (JString(key).toLowerCase() !== lower) continue;
        const value = rawHeaders[key];
        if (Array.isArray(value)) {
          for (let i = 0; i < value.length; i++) {
            if (value[i] !== null && value[i] !== undefined) {
              values.push(JString(value[i]));
            }
          }
        } else if (value !== null && value !== undefined) {
          values.push(JString(value));
        }
      }
    }
    return values;
  }

  function __firstHeader(rawHeaders, name) {
    const values = __headerValueList(rawHeaders, name);
    return values.length ? values[0] : null;
  }

  function __makeCaseInsensitiveHeaderObject(headers) {
    const result = {};
    if (headers && typeof headers === 'object') {
      for (const key in headers) {
        if (Object.prototype.hasOwnProperty.call(headers, key) &&
            headers[key] !== null && headers[key] !== undefined) {
          result[JString(key)] = JString(headers[key]);
        }
      }
    }
    return result;
  }

  function __setCaseInsensitiveHeader(headers, name, value, append) {
    const key = JString(name);
    const lower = key.toLowerCase();
    if (append) {
      for (const existing in headers) {
        if (Object.prototype.hasOwnProperty.call(headers, existing) &&
            existing.toLowerCase() === lower) {
          headers[existing] = JString(headers[existing]) + ', ' + JString(value);
          return;
        }
      }
      headers[key] = JString(value);
      return;
    }
    for (const existing in headers) {
      if (Object.prototype.hasOwnProperty.call(headers, existing) &&
          existing.toLowerCase() === lower) {
        delete headers[existing];
      }
    }
    if (value !== null && value !== undefined) headers[key] = JString(value);
  }

  function __performLegadoHttp(url, options) {
    const opts = options || {};
    const headers = __makeCaseInsensitiveHeaderObject(opts.headers);
    const method = opts.method
      ? JString(opts.method).toUpperCase() : 'GET';
    const option = {};
    if (method !== 'GET') option.method = method;
    if (Object.keys(headers).length > 0) option.headers = headers;
    if (opts.body !== undefined && opts.body !== null) {
      option.body = JString(opts.body);
    }
    if (opts.hex) option.type = 'hex';
    let target = JString(url);
    if (Object.keys(option).length > 0) {
      target = target + ',' + JSON.stringify(option);
    }
    const args = [target];
    const timeout = Number(opts.timeout) || 0;
    if (timeout > 0) {
      args.push(null);
      args.push(timeout);
    }
    const data = __call('java.getStrResponse', args);
    if (!data || typeof data !== 'object') {
      return { url: target, statusCode: 0, body: '', headers: {} };
    }
    return data;
  }

  function __responseBytes(data, asHex) {
    const text = data && data.body !== null && data.body !== undefined
      ? JString(data.body) : '';
    if (!text.length) return [];
    if (asHex && text.length % 2 === 0 && /^[0-9a-fA-F]+$/.test(text)) {
      return __hexToJsBytes(text);
    }
    return __rawStrToBytes(text, 'UTF-8');
  }

  function __responseTextBytes(data) {
    const text = data && data.body !== null && data.body !== undefined
      ? JString(data.body) : '';
    return __rawStrToBytes(text, 'UTF-8');
  }

  function __decodeResponseBytes(bytes, headers) {
    let charset = 'UTF-8';
    const contentType = __firstHeader(headers, 'content-type') || '';
    const match = /charset\s*=\s*["']?([^;"'\s]+)/i.exec(contentType);
    if (match) charset = match[1].toUpperCase();
    try {
      return JString(__call('java.bytesToStr', [bytes, charset]) || '');
    } catch (_) {
      return JString(__call('java.bytesToStr', [bytes, 'UTF-8']) || '');
    }
  }

  function __makeHeaderFieldsMap(rawHeaders) {
    return {
      get: function (name) {
        return new Packages.java.util.ArrayList(__headerValueList(rawHeaders, name));
      },
      containsKey: function (name) {
        return __headerValueList(rawHeaders, name).length > 0;
      },
      isEmpty: function () {
        return !rawHeaders || Object.keys(rawHeaders).length === 0;
      },
      size: function () {
        return rawHeaders ? Object.keys(rawHeaders).length : 0;
      },
      keySet: function () {
        return new Packages.java.util.ArrayList(
          rawHeaders ? Object.keys(rawHeaders) : []);
      }
    };
  }

  function __JavaInputStream() {}
  Object.setPrototypeOf(
    __JavaByteArrayInputStream.prototype,
    __JavaInputStream.prototype
  );
  function __JavaInetSocketAddress(host, port) {
    if (!(this instanceof __JavaInetSocketAddress)) {
      return new __JavaInetSocketAddress(host, port);
    }
    this._host = host && host.__legado_javastring__ ? host._value : JString(host);
    this._port = Number(port) || 0;
  }
  __JavaInetSocketAddress.prototype.getHostName = function () { return this._host; };
  __JavaInetSocketAddress.prototype.getHostString = function () { return this._host; };
  __JavaInetSocketAddress.prototype.getPort = function () { return this._port; };
  __JavaInetSocketAddress.prototype.toString = function () {
    return this._host + ':' + this._port;
  };
  function __JavaSocket() {}
  __JavaSocket.prototype.connect = function (address, timeout) {
    let host = '';
    let port = 0;
    if (address && typeof address === 'object' &&
        typeof address.getHostName === 'function') {
      host = address.getHostName();
      port = Number(address.getPort()) || 0;
    } else if (address && typeof address === 'object') {
      host = JString(address.host || address.hostname || address._host || '');
      port = Number(address.port || address._port) || 0;
    } else {
      host = JString(address);
      port = Number(timeout) || 0;
      timeout = arguments.length > 2 ? arguments[2] : undefined;
    }
    const timeoutMs = Number(timeout) || 0;
    __call('java.socketConnect', [host, port, timeoutMs]);
    return undefined;
  };
  __JavaSocket.prototype.close = function () { return undefined; };
  __JavaSocket.prototype.isConnected = function () { return true; };
  __JavaSocket.prototype.isClosed = function () { return false; };
  __JavaSocket.prototype.setSoTimeout = function () { return undefined; };
  __JavaSocket.prototype.setTcpNoDelay = function () { return undefined; };

  function __JavaURLConnection(url) {
    if (!(this instanceof __JavaURLConnection)) {
      return new __JavaURLConnection(url);
    }
    this._url = JString(url);
    this._method = 'GET';
    this._headers = {};
    this._output = [];
    this._connectTimeout = 0;
    this._readTimeout = 0;
    this._data = null;
    this._bytes = null;
    this._responseHeaders = {};
  }
  __JavaURLConnection.prototype.setRequestMethod = function (method) {
    this._method = JString(method).toUpperCase();
  };
  __JavaURLConnection.prototype.getRequestMethod = function () {
    return this._method;
  };
  __JavaURLConnection.prototype.setDoOutput = function () { return undefined; };
  __JavaURLConnection.prototype.setDoInput = function () { return undefined; };
  __JavaURLConnection.prototype.setRequestProperty = function (name, value) {
    __setCaseInsensitiveHeader(this._headers, name, value, false);
  };
  __JavaURLConnection.prototype.addRequestProperty = function (name, value) {
    __setCaseInsensitiveHeader(this._headers, name, value, true);
  };
  __JavaURLConnection.prototype.setConnectTimeout = function (value) {
    this._connectTimeout = Number(value) || 0;
  };
  __JavaURLConnection.prototype.setReadTimeout = function (value) {
    this._readTimeout = Number(value) || 0;
  };
  __JavaURLConnection.prototype.setInstanceFollowRedirects = function () {
    return undefined;
  };
  __JavaURLConnection.prototype.setHostnameVerifier = function () {
    return undefined;
  };
  __JavaURLConnection.prototype.setUseCaches = function () { return undefined; };
  __JavaURLConnection.prototype.getOutputStream = function () {
    const self = this;
    const stream = {
      write: function (data, offset, length) {
        if (typeof data === 'number') {
          self._output.push(Number(data) & 255);
          return;
        }
        const bytes = __javaBytes(data);
        const start = offset === undefined ? 0 : Number(offset);
        const count = length === undefined
          ? bytes.length - start : Number(length);
        for (let i = 0; i < count; i++) {
          self._output.push(bytes[start + i] & 255);
        }
      },
      flush: function () { return undefined; },
      close: function () { return undefined; }
    };
    return stream;
  };
  __JavaURLConnection.prototype._load = function () {
    if (this._data) return;
    let body;
    if (this._output.length > 0) {
      try {
        body = JString(__call('java.bytesToStr', [this._output, 'UTF-8']) || '');
      } catch (_) {
        body = '';
      }
    }
    const timeout = Math.max(this._connectTimeout || 0, this._readTimeout || 0);
    const data = __performLegadoHttp(this._url, {
      method: this._method,
      headers: this._headers,
      body: body,
      hex: true,
      timeout: timeout
    });
    this._data = data;
    this._responseHeaders = data.headers || {};
    this._bytes = __responseBytes(data, true);
  };
  __JavaURLConnection.prototype.connect = function () {
    this._load();
  };
  __JavaURLConnection.prototype.getResponseCode = function () {
    this._load();
    return Number(this._data.statusCode) || 0;
  };
  __JavaURLConnection.prototype.getResponseMessage = function () {
    this._load();
    return this._data.message ? JString(this._data.message) : '';
  };
  __JavaURLConnection.prototype.getInputStream = function () {
    this._load();
    return new __JavaByteArrayInputStream(this._bytes);
  };
  __JavaURLConnection.prototype.getErrorStream = function () {
    this._load();
    if ((Number(this._data.statusCode) || 0) < 400) return null;
    return new __JavaByteArrayInputStream(this._bytes);
  };
  __JavaURLConnection.prototype.getHeaderField = function (name) {
    this._load();
    return __firstHeader(this._responseHeaders, name);
  };
  __JavaURLConnection.prototype.getHeaderFields = function () {
    this._load();
    return __makeHeaderFieldsMap(this._responseHeaders);
  };
  __JavaURLConnection.prototype.getContentEncoding = function () {
    this._load();
    const values = __headerValueList(this._responseHeaders, 'content-encoding');
    return values.length ? values[0] : null;
  };
  __JavaURLConnection.prototype.getContentType = function () {
    this._load();
    return __firstHeader(this._responseHeaders, 'content-type');
  };
  __JavaURLConnection.prototype.getContentLength = function () {
    this._load();
    return this._bytes ? this._bytes.length : 0;
  };
  __JavaURLConnection.prototype.getURL = function () {
    return new __JavaURL(this._url);
  };
  __JavaURLConnection.prototype.disconnect = function () {
    return undefined;
  };

  function __OkHttpMediaType(value) {
    if (!(this instanceof __OkHttpMediaType)) {
      return new __OkHttpMediaType(value);
    }
    this.__okhttp_media_type__ = true;
    this._value = value === null || value === undefined
      ? '' : JString(value);
  }
  __OkHttpMediaType.prototype.toString = function () { return this._value; };
  __OkHttpMediaType.prototype.valueOf = function () { return this._value; };
  __OkHttpMediaType.parse = function (value) {
    if (value === null || value === undefined) return null;
    return new __OkHttpMediaType(value);
  };
  __OkHttpMediaType.get = function (value) {
    return __OkHttpMediaType.parse(value);
  };

  function __OkHttpRequestBody(mediaType, bytes) {
    this.__okhttp_body__ = true;
    this._mediaType = mediaType && mediaType.__okhttp_media_type__
      ? mediaType : (mediaType ? new __OkHttpMediaType(mediaType) : null);
    this._bytes = bytes ? bytes.slice() : [];
  }
  __OkHttpRequestBody.prototype.contentType = function () {
    return this._mediaType;
  };
  __OkHttpRequestBody.prototype.length = function () {
    return this._bytes.length;
  };
  __OkHttpRequestBody.prototype.toString = function () {
    return JString(__call('java.bytesToStr', [this._bytes, 'UTF-8']) || '');
  };
  __OkHttpRequestBody.prototype.writeTo = function (buffer) {
    if (buffer && typeof buffer.write === 'function') {
      buffer.write(this._bytes);
    }
  };
  __OkHttpRequestBody.create = function (a, b, c) {
    let mediaType = null;
    let content = b;
    if (a && typeof a === 'object' && a.__okhttp_media_type__) {
      mediaType = a;
      content = b;
    } else if (typeof a === 'string' ||
        (a && a.__legado_javastring__)) {
      mediaType = new __OkHttpMediaType(a);
      content = b;
    } else {
      content = a;
    }
    if (content === undefined && c !== undefined) content = c;
    let bytes;
    if (content === null || content === undefined) {
      bytes = [];
    } else if (typeof content === 'string' ||
        (content && content.__legado_javastring__)) {
      bytes = __rawStrToBytes(content, 'UTF-8');
    } else if (Array.isArray(content) || __isByteBuffer(content) ||
        (content && content.__legado_javalist__) ||
        (content && content.__legado_javabytearray__)) {
      bytes = __javaBytes(content);
    } else {
      bytes = __rawStrToBytes(JString(content), 'UTF-8');
    }
    return new __OkHttpRequestBody(mediaType, bytes);
  };

  function __OkHttpRequest(url, method, headers, body) {
    this.url = JString(url);
    this.method = JString(method || 'GET').toUpperCase();
    this.headers = __makeCaseInsensitiveHeaderObject(headers);
    this.body = body || null;
  }

  function __OkHttpRequestBuilder() {
    if (!(this instanceof __OkHttpRequestBuilder)) {
      return new __OkHttpRequestBuilder();
    }
    this._url = '';
    this._headers = {};
    this._method = 'GET';
    this._body = null;
  }
  __OkHttpRequestBuilder.prototype.url = function (url) {
    this._url = url && url.__legado_javastring__ ? url._value : JString(url);
    return this;
  };
  __OkHttpRequestBuilder.prototype.addHeader = function (name, value) {
    __setCaseInsensitiveHeader(this._headers, name, value, true);
    return this;
  };
  __OkHttpRequestBuilder.prototype.header = function (name, value) {
    __setCaseInsensitiveHeader(this._headers, name, value, false);
    return this;
  };
  __OkHttpRequestBuilder.prototype.removeHeader = function (name) {
    __setCaseInsensitiveHeader(this._headers, name, null, false);
    return this;
  };
  __OkHttpRequestBuilder.prototype.get = function () {
    this._method = 'GET';
    this._body = null;
    return this;
  };
  __OkHttpRequestBuilder.prototype.head = function () {
    this._method = 'HEAD';
    this._body = null;
    return this;
  };
  __OkHttpRequestBuilder.prototype.post = function (body) {
    this._method = 'POST';
    this._body = body || null;
    return this;
  };
  __OkHttpRequestBuilder.prototype.put = function (body) {
    this._method = 'PUT';
    this._body = body || null;
    return this;
  };
  __OkHttpRequestBuilder.prototype.delete = function (body) {
    this._method = 'DELETE';
    this._body = body || null;
    return this;
  };
  __OkHttpRequestBuilder.prototype.patch = function (body) {
    this._method = 'PATCH';
    this._body = body || null;
    return this;
  };
  __OkHttpRequestBuilder.prototype.method = function (method, body) {
    this._method = JString(method).toUpperCase();
    this._body = body || null;
    return this;
  };
  __OkHttpRequestBuilder.prototype.tag = function () { return this; };
  __OkHttpRequestBuilder.prototype.build = function () {
    return new __OkHttpRequest(
      this._url, this._method, this._headers, this._body);
  };

  function __okHttpBodyText(body) {
    if (body === null || body === undefined) return undefined;
    if (body.__okhttp_body__) {
      return JString(__call('java.bytesToStr', [body._bytes, 'UTF-8']) || '');
    }
    if (typeof body === 'string' ||
        (body && body.__legado_javastring__)) {
      return JString(body);
    }
    if (Array.isArray(body) || __isByteBuffer(body) ||
        (body && body.__legado_javalist__)) {
      return JString(__call('java.bytesToStr', [__javaBytes(body), 'UTF-8']) || '');
    }
    return JString(body);
  }

  function __OkHttpResponse(data) {
    this._data = data || { statusCode: 0, body: '', headers: {} };
    this._rawHeaders = this._data.headers || {};
    this._bytes = null;
  }
  __OkHttpResponse.prototype._ensureBytes = function () {
    if (this._bytes === null) {
      this._bytes = __responseBytes(this._data, true);
    }
    return this._bytes;
  };
  __OkHttpResponse.prototype.code = function () {
    return Number(this._data.statusCode) || 0;
  };
  __OkHttpResponse.prototype.statusCode = __OkHttpResponse.prototype.code;
  __OkHttpResponse.prototype.isSuccessful = function () {
    const code = this.code();
    return code >= 200 && code < 300;
  };
  __OkHttpResponse.prototype.message = function () {
    return this._data.message ? JString(this._data.message) : '';
  };
  __OkHttpResponse.prototype.header = function (name) {
    return __firstHeader(this._rawHeaders, name);
  };
  __OkHttpResponse.prototype.headers = function () {
    return __makeHeaderFieldsMap(this._rawHeaders);
  };
  __OkHttpResponse.prototype.body = function () {
    return new __OkHttpResponseBody(this);
  };
  __OkHttpResponse.prototype.close = function () { return undefined; };

  function __OkHttpResponseBody(response) {
    this._response = response;
  }
  __OkHttpResponseBody.prototype.bytes = function () {
    return this._response._ensureBytes().slice();
  };
  __OkHttpResponseBody.prototype.string = function () {
    const bytes = this._response._ensureBytes();
    return __decodeResponseBytes(bytes, this._response._rawHeaders);
  };
  __OkHttpResponseBody.prototype.byteStream = function () {
    return new __JavaByteArrayInputStream(this._response._ensureBytes());
  };
  __OkHttpResponseBody.prototype.contentLength = function () {
    return this._response._ensureBytes().length;
  };
  __OkHttpResponseBody.prototype.contentType = function () {
    const value = __firstHeader(this._response._rawHeaders, 'content-type');
    return value ? new __OkHttpMediaType(value) : null;
  };
  __OkHttpResponseBody.prototype.close = function () { return undefined; };
  __OkHttpResponseBody.prototype.toString = function () {
    return this.string();
  };

  function __OkHttpCall(request) {
    this._request = request;
  }
  __OkHttpCall.prototype.execute = function () {
    const request = this._request;
    const headers = __makeCaseInsensitiveHeaderObject(request.headers);
    const bodyText = __okHttpBodyText(request.body);
    if (request.body && request.body.__okhttp_body__ &&
        request.body._mediaType &&
        !__firstHeader(headers, 'content-type')) {
      headers['Content-Type'] = request.body._mediaType.toString();
    }
    const data = __performLegadoHttp(request.url, {
      method: request.method,
      headers: headers,
      body: bodyText,
      hex: true
    });
    return new __OkHttpResponse(data);
  };
  __OkHttpCall.prototype.cancel = function () { return undefined; };
  __OkHttpCall.prototype.isExecuted = function () { return false; };

  function __OkHttpClient() {
    if (!(this instanceof __OkHttpClient)) return new __OkHttpClient();
  }
  __OkHttpClient.prototype.newCall = function (request) {
    return new __OkHttpCall(request);
  };
  __OkHttpClient.prototype.dispatcher = function () { return {}; };
  __OkHttpClient.prototype.close = function () { return undefined; };

  function __OkHttpHttpUrl(raw) {
    this._raw = raw && raw.__legado_javastring__ ? raw._value : JString(raw);
    this._url = new __JavaURL(this._raw);
  }
  __OkHttpHttpUrl.parse = function (value) {
    if (value === null || value === undefined) return null;
    const text = value && value.__legado_javastring__
      ? value._value : JString(value);
    if (!/^[a-zA-Z][a-zA-Z0-9+.-]*:\/\//.test(text.trim())) return null;
    return new __OkHttpHttpUrl(text.trim());
  };
  __OkHttpHttpUrl.prototype.host = function () {
    return this._url.getHost();
  };
  __OkHttpHttpUrl.prototype.scheme = function () {
    return this._url.getProtocol();
  };
  __OkHttpHttpUrl.prototype.port = function () {
    const port = this._url.getPort();
    return port === -1 ? this._url.getDefaultPort() : port;
  };
  __OkHttpHttpUrl.prototype.encodedPath = function () {
    return this._url.getPath();
  };
  __OkHttpHttpUrl.prototype.toString = function () { return this._raw; };
  __OkHttpHttpUrl.prototype.topPrivateDomain = function () {
    const host = this.host();
    if (!host || /^\d+(?:\.\d+){3}$/.test(host)) return null;
    const parts = host.split('.');
    if (parts.length <= 2) return host;
    const lastTwo = parts.slice(-2).join('.').toLowerCase();
    const doubleSuffixes = [
      'com.cn', 'net.cn', 'org.cn', 'gov.cn', 'edu.cn', 'ac.cn',
      'com.hk', 'com.tw', 'com.mo', 'co.uk', 'co.jp', 'ne.jp',
      'com.au', 'net.au', 'com.sg', 'com.my', 'com.br', 'co.kr'
    ];
    const take = doubleSuffixes.indexOf(lastTwo) >= 0 ? 3 : 2;
    return parts.slice(-take).join('.');
  };

  // ---------------------------------------------------------------------------
  // 挂载到 Packages
  // ---------------------------------------------------------------------------

  Packages.java = Packages.java || {};
  Packages.java.lang = Packages.java.lang || {};
  Packages.java.lang.String = __JavaString;
  Packages.java.lang.StringBuilder = __JavaStringBuilder;
  Packages.java.lang.System = __JavaSystem;
  Packages.java.lang.Byte = __JavaByteType;
  Packages.java.lang.Thread = {
    sleep: function () { return null; }
  };
  Packages.java.lang.reflect = { Array: __JavaArray };

  Packages.java.io = {
    InputStream: __JavaInputStream,
    ByteArrayInputStream: __JavaByteArrayInputStream,
    ByteArrayOutputStream: __JavaByteArrayOutputStream,
    BufferedReader: __JavaBufferedReader,
    InputStreamReader: __JavaInputStreamReader
  };
  Packages.java.util = Packages.java.util || {};
  Packages.java.util.ArrayList = Packages.java.util.ArrayList;
  Packages.java.util.HashMap = Packages.java.util.HashMap;
  Packages.java.util.concurrent = Packages.java.util.concurrent || {};
  Packages.java.util.concurrent.locks = {
    LockSupport: __JavaLockSupport
  };
  Packages.java.util.Arrays = __JavaArrays;
  Packages.java.util.Base64 = __JavaBase64;
  Packages.java.util.UUID = {
    randomUUID: function () {
      return JString(__call('java.randomUUID', []) || '');
    }
  };
  Packages.java.util.zip = {
    GZIPInputStream: __JavaGZIPInputStream,
    GZIPOutputStream: __JavaGZIPOutputStream,
    Inflater: __JavaInflater,
    InflaterInputStream: __JavaInflaterInputStream
  };
  Packages.java.security = {
    MessageDigest: __JavaMessageDigest,
    SecureRandom: __JavaSecureRandom
  };
  Packages.java.math = {
    BigInteger: __JavaBigIntegerFactory
  };
  Packages.java.nio = {
    ByteBuffer: __JavaByteBuffer,
    charset: {
      Charset: __JavaCharset,
      StandardCharsets: __StandardCharsets
    }
  };
  Packages.java.net = {
    URL: __JavaURL,
    URLConnection: __JavaURLConnection,
    HttpURLConnection: __JavaURLConnection,
    InetSocketAddress: __JavaInetSocketAddress,
    Socket: __JavaSocket,
    URLEncoder: __JavaUrlEncoder,
    URLDecoder: __JavaUrlDecoder
  };
  Packages.javax = Packages.javax || {};
  Packages.javax.net = Packages.javax.net || {};
  Packages.javax.net.ssl = {
    HostnameVerifier: function HostnameVerifier() {},
    SSLContext: function SSLContext() {}
  };
  Packages.javax.crypto = {
    Cipher: __JavaCipher,
    Mac: __JavaMac,
    spec: {
      SecretKeySpec: __JavaSecretKeySpec,
      IvParameterSpec: __JavaIvParameterSpec,
      GCMParameterSpec: __JavaGCMParameterSpec
    }
  };
  Packages.android = Packages.android || {};
  Packages.android.util = {
    Base64: __AndroidBase64
  };
  Packages.android.graphics = {
    Bitmap: __AndroidBitmap,
    BitmapFactory: __AndroidBitmapFactory,
    Canvas: __AndroidCanvas,
    Paint: __AndroidPaint,
    Rect: __AndroidRect
  };
  Packages.android.graphics.Bitmap.Config = __AndroidBitmap.Config;
  Packages.android.graphics.Bitmap.CompressFormat =
    __AndroidBitmap.CompressFormat;
  Packages.io = Packages.io || {};
  Packages.io.legado = Packages.io.legado || {};
  Packages.io.legado.app = Packages.io.legado.app || {};
  Packages.io.legado.app.help = Packages.io.legado.app.help || {};
  Packages.io.legado.app.help.http = Packages.io.legado.app.help.http || {};
  Packages.io.legado.app.help.http.StrResponse = __LegadoStrResponse;
  Packages.io.legado.app.model = Packages.io.legado.app.model || {};
  Packages.io.legado.app.model.analyzeRule =
    Packages.io.legado.app.model.analyzeRule || {};
  Packages.io.legado.app.model.analyzeRule.AnalyzeRule =
    __LegadoAnalyzeRule;
  Packages.okio = Packages.okio || {};
  Packages.okio.Buffer = __OkioBuffer;

  Packages.cn = Packages.cn || {};
  Packages.cn.hutool = Packages.cn.hutool || {};
  Packages.cn.hutool.core = Packages.cn.hutool.core || {};
  Packages.cn.hutool.core.util = Packages.cn.hutool.core.util || {};
  Packages.cn.hutool.core.util.HexUtil = __HutoolHexUtil;
  Packages.cn.hutool.crypto = Packages.cn.hutool.crypto || {};
  Packages.cn.hutool.crypto.digest = Packages.cn.hutool.crypto.digest || {};
  Packages.cn.hutool.crypto.digest.DigestUtil = __HutoolDigestUtil;

  Packages.com = Packages.com || {};
  Packages.com.jayway = Packages.com.jayway || {};
  Packages.com.jayway.jsonpath = Packages.com.jayway.jsonpath || {};
  Packages.com.jayway.jsonpath.JsonPath = __JaywayJsonPath;
  if (typeof globalThis.com === 'undefined') globalThis.com = Packages.com;

  Packages.okhttp3 = Packages.okhttp3 || {};
  Packages.okhttp3.OkHttpClient = __OkHttpClient;
  Packages.okhttp3.MediaType = __OkHttpMediaType;
  Packages.okhttp3.RequestBody = __OkHttpRequestBody;
  Packages.okhttp3.Request = { Builder: __OkHttpRequestBuilder };
  Packages.okhttp3.HttpUrl = __OkHttpHttpUrl;
  Packages.okhttp3.Response = __OkHttpResponse;

  if (typeof globalThis.JavaAdapter === 'undefined') {
    globalThis.JavaAdapter = function (iface, impl) { return impl; };
  }
  globalThis.javax = Packages.javax;
})();
''';
