import 'package:shelf/shelf.dart';
import 'package:shelf_static/shelf_static.dart';

import 'controller.dart';

class LocalServerStaticController with LocalServerController {
  const LocalServerStaticController(this._sitePath);

  final String Function() _sitePath;

  Future<Response> handle(Request request) async {
    final staticHandler = createStaticHandler(
      _sitePath(),
      defaultDocument: 'index.html',
      listDirectories: false,
      useHeaderBytesForContentType: true,
    );
    return staticHandler(request);
  }
}
