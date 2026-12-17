import 'package:wick/database/source_service.dart';
import 'package:wick/model/source_entity.dart';
import 'package:wick_local_server/wick_local_server.dart';

/// 基于应用 SQLite 书源表的 [SourceRepository] 实现。
class DatabaseSourceRepository implements SourceRepository {
  final SourceService _service = SourceService();

  @override
  Future<List<Map<String, dynamic>>> getAllSources() async {
    final sources = await _service.getAllSources();
    return sources.map((source) => source.toJson()).toList();
  }

  @override
  Future<bool> existsById(int id) async {
    return await _service.countSourceById(id) > 0;
  }

  @override
  Future<bool> existsByNameAndUrl(String name, String url) async {
    return await _service.countSourceByNameAndUrl(name, url) > 0;
  }

  @override
  Future<Map<String, dynamic>> getSourceById(int id) async {
    final source = await _service.getBookSource(id);
    return source.toJson();
  }

  @override
  Future<Map<String, dynamic>> addSource(Map<String, dynamic> json) async {
    final source = SourceEntity.fromJson(json);
    await _service.addSources([source]);
    return source.toJson();
  }

  @override
  Future<Map<String, dynamic>> updateSource(
    int id,
    Map<String, dynamic> json,
  ) async {
    final source = await _service.getBookSource(id);
    final updated = source.updateWithJson(json);
    await _service.updateSource(updated);
    return updated.toJson();
  }

  @override
  Future<void> deleteSource(int id) async {
    await _service.destroySource(id);
  }
}
