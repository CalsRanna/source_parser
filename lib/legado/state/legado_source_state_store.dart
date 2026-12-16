import 'dart:convert';
import 'dart:io';

/// 单个 Legado 书源的可持久化状态（变量、登录 Header 与登录信息）。
class LegadoSourceState {
  String variable;

  String loginHeader;
  String loginInfo;
  LegadoSourceState({
    this.variable = '',
    this.loginHeader = '',
    this.loginInfo = '',
  });

  factory LegadoSourceState.fromJson(Map<dynamic, dynamic> json) {
    return LegadoSourceState(
      variable: json['variable']?.toString() ?? '',
      loginHeader: json['loginHeader']?.toString() ?? '',
      loginInfo: json['loginInfo']?.toString() ?? '',
    );
  }

  bool get isEmpty =>
      variable.isEmpty && loginHeader.isEmpty && loginInfo.isEmpty;

  Map<String, dynamic> toJson() {
    return {
      if (variable.isNotEmpty) 'variable': variable,
      if (loginHeader.isNotEmpty) 'loginHeader': loginHeader,
      if (loginInfo.isNotEmpty) 'loginInfo': loginInfo,
    };
  }
}

/// 按书源 key（通常是 `bookSourceUrl`）持久化 [LegadoSourceState]。
///
/// 未提供 [storageFile] 时仅保存在内存中。
class LegadoSourceStateStore {
  final File? storageFile;

  final Map<String, LegadoSourceState> _states = {};
  LegadoSourceStateStore({this.storageFile}) {
    if (storageFile != null && storageFile!.existsSync()) {
      try {
        final decoded = jsonDecode(storageFile!.readAsStringSync());
        if (decoded is Map) {
          decoded.forEach((key, value) {
            if (value is Map) {
              _states[key.toString()] = LegadoSourceState.fromJson(value);
            }
          });
        }
      } catch (_) {
        // 损坏的持久化文件直接忽略。
      }
    }
  }

  LegadoSourceState get(String key) {
    return _states[key] ?? LegadoSourceState();
  }

  void remove(String key) {
    if (_states.remove(key) != null) _scheduleSave();
  }

  void save(String key, LegadoSourceState state) {
    if (state.isEmpty) {
      _states.remove(key);
    } else {
      _states[key] = state;
    }
    _scheduleSave();
  }

  void _scheduleSave() {
    final file = storageFile;
    if (file == null) return;
    try {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(jsonEncode(
        _states.map((key, value) => MapEntry(key, value.toJson())),
      ));
    } catch (_) {
      // 持久化失败不影响当次操作。
    }
  }
}
