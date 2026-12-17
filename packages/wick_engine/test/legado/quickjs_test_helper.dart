import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// 在 `flutter test` 中为 `quickjs_engine` 准备原生动态库。
///
/// `quickjs_engine` 在测试环境会依次查找 `LIBQUICKJSC_TEST_PATH` 环境变量和
/// 项目根目录下的 `native/build/<libName>`。这里从 pub 缓存的包目录把预编译
/// 动态库复制到该位置，使真实 QuickJS 运行时可以在单元测试中执行。
void ensureQuickJsLibrary() {
  final override = Platform.environment['LIBQUICKJSC_TEST_PATH'];
  if (override != null && override.isNotEmpty) return;
  final libName = Platform.isWindows
      ? 'quickjs_c_bridge_plugin.dll'
      : Platform.isMacOS
      ? 'libquickjs_c_bridge_plugin.dylib'
      : 'libquickjs_c_bridge_plugin.so';
  final target = File(p.join('native', 'build', libName));
  if (target.existsSync()) return;

  final source = _locateLibrary(libName);
  if (source == null) return;
  target.parent.createSync(recursive: true);
  final temp = File('${target.path}.tmp.$pid');
  temp.writeAsBytesSync(source.readAsBytesSync());
  try {
    temp.renameSync(target.path);
  } catch (_) {
    if (!target.existsSync()) rethrow;
    temp.deleteSync();
  }
}

File? _findPackageConfig() {
  var dir = Directory.current.absolute;
  while (true) {
    final candidate = File(
      p.join(dir.path, '.dart_tool', 'package_config.json'),
    );
    if (candidate.existsSync()) return candidate;
    final parent = dir.parent;
    if (parent.path == dir.path) return null;
    dir = parent;
  }
}

File? _locateLibrary(String libName) {
  final configFile = _findPackageConfig();
  if (configFile == null) return null;
  try {
    final config = jsonDecode(configFile.readAsStringSync());
    if (config is! Map) return null;
    final packages = config['packages'];
    if (packages is! List) return null;
    for (final entry in packages) {
      if (entry is! Map || entry['name'] != 'quickjs_engine') continue;
      final rootUri = entry['rootUri'];
      if (rootUri is! String) continue;
      String rootPath;
      if (rootUri.startsWith('file://')) {
        rootPath = Uri.parse(rootUri).toFilePath();
      } else {
        rootPath = p.normalize(p.join(configFile.parent.path, rootUri));
      }
      final candidates = <String>[
        if (Platform.isMacOS) p.join(rootPath, 'macos', 'Frameworks', libName),
        if (Platform.isLinux) p.join(rootPath, 'native', 'build', libName),
        if (Platform.isWindows) p.join(rootPath, 'native', 'build', libName),
        p.join(rootPath, 'native', 'build', libName),
      ];
      for (final candidate in candidates) {
        final file = File(candidate);
        if (file.existsSync()) return file;
      }
    }
  } catch (_) {
    // 找不到时由运行时回退。
  }
  return null;
}
