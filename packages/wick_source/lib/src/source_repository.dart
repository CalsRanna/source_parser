/// 书源存储接口：由宿主持久化实现（wick 应用使用 SQLite `SourceService`）。
abstract class SourceRepository {
  /// 新增书源并返回写入后的 JSON 表示。
  Future<Map<String, dynamic>> addSource(Map<String, dynamic> json);

  Future<void> deleteSource(int id);

  Future<bool> existsById(int id);

  Future<bool> existsByNameAndUrl(String name, String url);

  Future<List<Map<String, dynamic>>> getAllSources();

  Future<Map<String, dynamic>> getSourceById(int id);

  /// 按 [id] 更新书源并返回更新后的 JSON 表示。
  Future<Map<String, dynamic>> updateSource(int id, Map<String, dynamic> json);
}
