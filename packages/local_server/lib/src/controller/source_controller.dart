import 'dart:convert';

import 'package:shelf/shelf.dart';

import '../source_repository.dart';
import 'controller.dart';

class LocalServerSourceController with LocalServerController {
  LocalServerSourceController(this._repository);

  final SourceRepository _repository;

  Future<Response> index(Request request) async {
    final sources = await _repository.getAllSources();
    return response(sources);
  }

  Future<Response> show(Request request, String id) async {
    try {
      final sourceId = int.parse(id);
      if (!await _repository.existsById(sourceId)) return response(null);
      final source = await _repository.getSourceById(sourceId);
      return response(source);
    } catch (e) {
      return error(e);
    }
  }

  Future<Response> store(Request request) async {
    try {
      final body = await request.readAsString();
      final json = jsonDecode(body) as Map<String, dynamic>;
      final exists = await _repository.existsByNameAndUrl(
        json['name']?.toString() ?? '',
        json['url']?.toString() ?? '',
      );
      if (exists) return error('Source already exists');
      final created = await _repository.addSource(json);
      return response(created, statusCode: 201);
    } catch (e) {
      return error(e);
    }
  }

  Future<Response> update(Request request, String id) async {
    try {
      final sourceId = int.parse(id);
      final body = await request.readAsString();
      final json = jsonDecode(body) as Map<String, dynamic>;
      final updated = await _repository.updateSource(sourceId, json);
      return response(updated);
    } catch (e) {
      return error(e);
    }
  }

  Future<Response> destroy(Request request, String id) async {
    try {
      final sourceId = int.parse(id);
      if (!await _repository.existsById(sourceId)) {
        return error('Source not found');
      }
      await _repository.deleteSource(sourceId);
      return response(<String, dynamic>{}, statusCode: 204);
    } catch (e) {
      return error(e);
    }
  }
}
