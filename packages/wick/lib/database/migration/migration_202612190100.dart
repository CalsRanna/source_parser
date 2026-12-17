import 'package:wick/database/service.dart';

/// 创建设置表。
///
/// 此前所有迁移都未创建 `settings` 表，而 `SettingService` 始终读写该表；
/// 表缺失会让 `AppSettingViewModel.initSignals()` 直接抛错，发现页因此
/// 拿不到书源列表。
class Migration202612190100 {
  static final createSettingsTableSql = '''
CREATE TABLE IF NOT EXISTS settings (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  cache_duration REAL NOT NULL DEFAULT 8.0,
  color_seed TEXT NOT NULL DEFAULT '#FF63BBD0',
  dark_mode INTEGER NOT NULL DEFAULT 0,
  debug_mode INTEGER NOT NULL DEFAULT 0,
  e_ink_mode INTEGER NOT NULL DEFAULT 0,
  explore_source INTEGER NOT NULL DEFAULT 0,
  max_concurrent REAL NOT NULL DEFAULT 16.0,
  search_filter INTEGER NOT NULL DEFAULT 0,
  shelf_mode TEXT NOT NULL DEFAULT 'list',
  theme_id INTEGER NOT NULL DEFAULT 0,
  timeout INTEGER NOT NULL DEFAULT 30000,
  turning_mode INTEGER NOT NULL DEFAULT 3
);
''';

  Future<void> migrate() async {
    var laconic = DatabaseService.instance.laconic;
    var count = await laconic
        .table('migrations')
        .where('name', 'migration_202612190100')
        .count();
    if (count > 0) return;
    await laconic.statement(createSettingsTableSql);
    await laconic.table('migrations').insert([
      {'name': 'migration_202612190100'},
    ]);
  }
}
