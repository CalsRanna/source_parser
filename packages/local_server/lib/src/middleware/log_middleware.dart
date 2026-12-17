import 'package:shelf/shelf.dart';

class LocalServerLogMiddleware {
  const LocalServerLogMiddleware(this._log);

  final void Function(String message) _log;

  Middleware get middleware => _createMiddleware();

  Middleware _createMiddleware() {
    return createMiddleware(
      requestHandler: (Request request) {
        _log('${request.method} ${request.url}');
        return null;
      },
    );
  }
}
