import 'dart:convert';
import 'dart:io';

/// Legado JS `cache` 对象的内存实现（支持过期时间与仅内存 LRU 语义）。
///
/// 可选 [storageFile] 用于把 `put` 的字符串缓存持久化到 JSON 文件。
class LegadoJsCache {
  final File? storageFile;

  final Map<String, _CacheEntry> _entries = {};
  final Map<String, String> _files = {};
  final Map<String, Object?> _memory = {};
  LegadoJsCache({this.storageFile}) {
    _loadFromDisk();
  }

  void clear() {
    _entries.clear();
    _files.clear();
    _memory.clear();
    _saveToDisk();
  }

  void delete(String key) {
    _entries.remove(key);
    _saveToDisk();
  }

  void deleteMemory(String key) {
    _memory.remove(key);
  }

  String? get(String key, [Object? onlyDisk]) {
    final entry = _entries[key];
    if (entry == null) return null;
    if (entry.deadline != 0 &&
        entry.deadline < DateTime.now().millisecondsSinceEpoch) {
      _entries.remove(key);
      _saveToDisk();
      return null;
    }
    return entry.value;
  }

  String? getFile(String key) {
    return _files[key];
  }

  Object? getFromMemory(String key) {
    return _memory[key];
  }

  /// `cache.put(key, value, saveTime)`：saveTime 单位为秒，0 表示永不过期。
  void put(String key, Object? value, [Object? saveTime]) {
    final text = value?.toString() ?? '';
    final seconds = saveTime is num
        ? saveTime.toInt()
        : int.tryParse(saveTime?.toString() ?? '') ?? 0;
    final deadline = seconds == 0
        ? 0
        : DateTime.now().millisecondsSinceEpoch + seconds * 1000;
    _entries[key] = _CacheEntry(text, deadline);
    if (deadline == 0) {
      _memory[key] = text;
    }
    _saveToDisk();
  }

  void putFile(String key, Object? value, [Object? saveTime]) {
    final seconds = saveTime is num
        ? saveTime.toInt()
        : int.tryParse(saveTime?.toString() ?? '') ?? 0;
    final deadline = seconds == 0
        ? 0
        : DateTime.now().millisecondsSinceEpoch + seconds * 1000;
    if (deadline != 0 && deadline < DateTime.now().millisecondsSinceEpoch) {
      _files.remove(key);
      return;
    }
    _files[key] = value?.toString() ?? '';
  }

  void putMemory(String key, Object? value) {
    _memory.remove(key);
    _memory[key] = value;
  }

  void _loadFromDisk() {
    final file = storageFile;
    if (file == null || !file.existsSync()) return;
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is Map) {
        final entries = decoded['entries'];
        if (entries is Map) {
          entries.forEach((key, value) {
            if (value is Map) {
              final deadline = value['deadline'];
              _entries[key.toString()] = _CacheEntry(
                value['value']?.toString() ?? '',
                deadline is num ? deadline.toInt() : 0,
              );
            }
          });
        }
      }
    } catch (_) {
      // 损坏的缓存文件直接忽略。
    }
  }

  void _saveToDisk() {
    final file = storageFile;
    if (file == null) return;
    try {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
        jsonEncode({
          'entries': _entries.map(
            (key, value) => MapEntry(key, {
              'value': value.value,
              'deadline': value.deadline,
            }),
          ),
        }),
      );
    } catch (_) {
      // 持久化失败不影响 JS 执行。
    }
  }
}

class _CacheEntry {
  final String value;

  final int deadline;
  _CacheEntry(this.value, this.deadline);
}
