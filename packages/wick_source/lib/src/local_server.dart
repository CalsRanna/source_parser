import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'controller/source_controller.dart';
import 'controller/static_controller.dart';
import 'middleware/cors_middleware.dart';
import 'middleware/log_middleware.dart';
import 'source_repository.dart';

/// 本地书源服务路由与中间件装配，不绑定任何 Flutter/IO 宿主能力。
class LocalServer {
  final SourceRepository _repository;

  final String Function() _sitePath;
  final void Function(String message)? _logger;
  LocalServer({
    required SourceRepository repository,
    required String Function() sitePath,
    void Function(String message)? logger,
  }) : _repository = repository,
       _sitePath = sitePath,
       _logger = logger;

  Handler get handler {
    var pipeline = Pipeline().addMiddleware(
      LocalServerCorsMiddleware().middleware,
    );
    final log = _logger;
    if (log != null) {
      pipeline = pipeline.addMiddleware(
        LocalServerLogMiddleware(log).middleware,
      );
    }
    return pipeline.addHandler(buildRouter().call);
  }

  Router buildRouter() {
    final router = Router();
    final sourceController = LocalServerSourceController(_repository);
    router.get('/api/source', sourceController.index);
    router.get('/api/source/<id>', sourceController.show);
    router.post('/api/source', sourceController.store);
    router.put('/api/source/<id>', sourceController.update);
    router.delete('/api/source/<id>', sourceController.destroy);

    final staticController = LocalServerStaticController(_sitePath);
    const route = '/<ignored|.*>';
    router.get(route, staticController.handle);

    // response all options request for cors
    router.options(route, (request) => Response.ok(''));
    return router;
  }
}
