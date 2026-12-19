import 'package:wick/database/service.dart';

/// 清理已移除的云阅读模块遗留的三张表（含其索引）。
///
/// 新装设备不会再创建这些表，因此统一使用 `IF EXISTS`。
class Migration202612190200 {
  static final dropTablesSqls = [
    'DROP TABLE IF EXISTS cloud_available_sources;',
    'DROP TABLE IF EXISTS cloud_chapters;',
    'DROP TABLE IF EXISTS cloud_books;',
  ];

  Future<void> migrate() async {
    var laconic = DatabaseService.instance.laconic;
    var count = await laconic
        .table('migrations')
        .where('name', 'migration_202612190200')
        .count();
    if (count > 0) return;
    for (var sql in dropTablesSqls) {
      await laconic.statement(sql);
    }
    await laconic.table('migrations').insert([
      {'name': 'migration_202612190200'},
    ]);
  }
}
