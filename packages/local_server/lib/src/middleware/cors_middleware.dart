import 'package:shelf/shelf.dart';

class LocalServerCorsMiddleware {
  const LocalServerCorsMiddleware();

  Middleware get middleware => _createMiddleware();

  Middleware _createMiddleware() {
    const corsHeaders = {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization',
      'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
      'Access-Control-Allow-Credentials': 'true',
      'Access-Control-Max-Age': '1728000',
    };
    return createMiddleware(
      responseHandler: (Response response) {
        final headers = {...response.headers, ...corsHeaders};
        return response.change(headers: headers);
      },
    );
  }
}
