import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wick_local_server/wick_local_server.dart';

class _MemorySourceRepository implements SourceRepository {
  final Map<int, Map<String, dynamic>> _store = {};
  int _nextId = 1;

  @override
  Future<List<Map<String, dynamic>>> getAllSources() async =>
      _store.values.toList();

  @override
  Future<bool> existsById(int id) async => _store.containsKey(id);

  @override
  Future<bool> existsByNameAndUrl(String name, String url) async =>
      _store.values.any((s) => s['name'] == name && s['url'] == url);

  @override
  Future<Map<String, dynamic>> getSourceById(int id) async =>
      Map<String, dynamic>.from(_store[id]!);

  @override
  Future<Map<String, dynamic>> addSource(Map<String, dynamic> json) async {
    final id = _nextId++;
    final stored = {...json, 'id': id};
    _store[id] = stored;
    return stored;
  }

  @override
  Future<Map<String, dynamic>> updateSource(
    int id,
    Map<String, dynamic> json,
  ) async {
    final updated = {..._store[id]!, ...json, 'id': id};
    _store[id] = updated;
    return updated;
  }

  @override
  Future<void> deleteSource(int id) async {
    _store.remove(id);
  }
}

Request _request(String method, String path, {Object? body}) {
  return Request(
    method,
    Uri.parse('http://localhost:8080$path'),
    body: body == null ? null : jsonEncode(body),
  );
}

void main() {
  late _MemorySourceRepository repository;
  late Handler handler;

  setUp(() {
    repository = _MemorySourceRepository();
    handler = LocalServer(
      repository: repository,
      sitePath: () => '/tmp/does-not-exist-site',
    ).handler;
  });

  test('CRUD /api/source', () async {
    final created = await handler(
      _request('POST', '/api/source', body: {
        'name': '测试源',
        'url': 'https://example.com',
      }),
    );
    expect(created.statusCode, 201);
    final createdJson = jsonDecode(await created.readAsString()) as Map;
    expect(createdJson['id'], 1);
    expect(createdJson['name'], '测试源');

    final duplicate = await handler(
      _request('POST', '/api/source', body: {
        'name': '测试源',
        'url': 'https://example.com',
      }),
    );
    expect(duplicate.statusCode, 500);
    expect(
      jsonDecode(await duplicate.readAsString()),
      {'message': 'Source already exists'},
    );

    final list = await handler(_request('GET', '/api/source'));
    expect(list.statusCode, 200);
    expect(jsonDecode(await list.readAsString()), hasLength(1));

    final shown = await handler(_request('GET', '/api/source/1'));
    expect(shown.statusCode, 200);
    expect((jsonDecode(await shown.readAsString()) as Map)['name'], '测试源');

    final missing = await handler(_request('GET', '/api/source/99'));
    expect(missing.statusCode, 404);

    final updated = await handler(
      _request('PUT', '/api/source/1', body: {'name': '改名源'}),
    );
    expect(updated.statusCode, 200);
    expect((jsonDecode(await updated.readAsString()) as Map)['name'], '改名源');

    final deleted = await handler(_request('DELETE', '/api/source/1'));
    expect(deleted.statusCode, 204);
    expect(await repository.existsById(1), isFalse);

    final deleteMissing = await handler(_request('DELETE', '/api/source/1'));
    expect(deleteMissing.statusCode, 500);
    expect(
      jsonDecode(await deleteMissing.readAsString()),
      {'message': 'Source not found'},
    );
  });

  test('CORS 响应头与 OPTIONS 预检', () async {
    final response = await handler(_request('OPTIONS', '/api/source'));
    expect(response.statusCode, 200);
    expect(response.headers['access-control-allow-origin'], '*');
    expect(response.headers['access-control-allow-methods'], contains('POST'));
  });
}
