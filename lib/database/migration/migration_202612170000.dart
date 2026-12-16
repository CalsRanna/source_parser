import 'package:source_parser/database/service.dart';

/// 为书源表增加引擎类型与 Legado 原始书源 JSON 字段。
class Migration202612170000 {
  static final addEngineColumnSql = '''
ALTER TABLE book_sources ADD COLUMN engine TEXT NOT NULL DEFAULT 'native';
''';
  static final addRawSourceColumnSql = '''
ALTER TABLE book_sources ADD COLUMN raw_source TEXT NOT NULL DEFAULT '';
''';

  Future<void> migrate() async {
    var laconic = DatabaseService.instance.laconic;
    var count = await laconic
        .table('migrations')
        .where('name', 'migration_202612170000')
        .count();
    if (count > 0) return;
    await laconic.statement(addEngineColumnSql);
    await laconic.statement(addRawSourceColumnSql);
    await laconic.table('migrations').insert([
      {'name': 'migration_202612170000'},
    ]);
  }
}
