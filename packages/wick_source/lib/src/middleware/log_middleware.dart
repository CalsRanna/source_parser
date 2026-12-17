import 'package:shelf/shelf.dart';

class LocalServerLogMiddleware {
  final void Function(String message) _log;

  const LocalServerLogMiddleware(this._log);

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
