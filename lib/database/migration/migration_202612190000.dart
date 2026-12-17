import 'package:source_parser/database/service.dart';

/// 书源表重建为 Legado 文本源结构（丢弃全部原生规则列与旧数据）。
class Migration202612190000 {
  static final createBookSourceTableSql = '''
CREATE TABLE book_sources (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL DEFAULT '',
  url TEXT NOT NULL DEFAULT '',
  enabled INTEGER NOT NULL DEFAULT 1,
  explore_enabled INTEGER NOT NULL DEFAULT 0,
  comment TEXT NOT NULL DEFAULT '',
  raw_source TEXT NOT NULL DEFAULT ''
);
''';

  Future<void> migrate() async {
    var laconic = DatabaseService.instance.laconic;
    var count = await laconic
        .table('migrations')
        .where('name', 'migration_202612190000')
        .count();
    if (count > 0) return;
    await laconic.statement('DROP TABLE IF EXISTS book_sources;');
    await laconic.statement(createBookSourceTableSql);
    await laconic.table('migrations').insert([
      {'name': 'migration_202612190000'},
    ]);
  }
}
