import 'package:source_parser/database/service.dart';

/// 为章节表增加 VIP/付费章节标记字段。
class Migration202612180000 {
  static final addChapterVipSql = '''
ALTER TABLE chapters ADD COLUMN is_vip INTEGER NOT NULL DEFAULT 0;
''';
  static final addChapterPaySql = '''
ALTER TABLE chapters ADD COLUMN is_pay INTEGER NOT NULL DEFAULT 0;
''';

  Future<void> migrate() async {
    var laconic = DatabaseService.instance.laconic;
    var count = await laconic
        .table('migrations')
        .where('name', 'migration_202612180000')
        .count();
    if (count > 0) return;
    await laconic.statement(addChapterVipSql);
    await laconic.statement(addChapterPaySql);
    await laconic.table('migrations').insert([
      {'name': 'migration_202612180000'},
    ]);
  }
}
