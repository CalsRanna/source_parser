import 'package:wick/database/service.dart';
import 'package:wick/model/replacement_entity.dart';

class ReplacementService {
  final _table = 'replacements';

  Future<void> addReplacement(ReplacementEntity replacement) async {
    var laconic = DatabaseService.instance.laconic;
    var json = replacement.toJson();
    json.remove('id');
    await laconic.table(_table).insert([json]);
  }

  Future<void> deleteReplacement(ReplacementEntity replacement) async {
    var laconic = DatabaseService.instance.laconic;
    await laconic.table(_table).where('id', replacement.id).delete();
  }

  Future<List<ReplacementEntity>> getReplacementsByBookId(int bookId) async {
    var laconic = DatabaseService.instance.laconic;
    var replacements = await laconic
        .table(_table)
        .where('book_id', bookId)
        .get();
    return replacements
        .map((replacement) => ReplacementEntity.fromJson(replacement.toMap()))
        .toList();
  }
}
