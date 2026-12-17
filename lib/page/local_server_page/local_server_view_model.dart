import 'dart:async';
import 'dart:io';

import 'package:network_info_plus/network_info_plus.dart';
import 'package:shelf/shelf_io.dart';
import 'package:wick/page/local_server_page/helper/decompressor.dart';
import 'package:wick/page/local_server_page/source_repository_impl.dart';
import 'package:wick/util/dialog_util.dart';
import 'package:wick/util/logger.dart';
import 'package:wick_local_server/wick_local_server.dart';

class LocalSourceViewModel {
  static const int _port = 8080;
  String site = '';

  Future<HttpServer?> serving() async {
    try {
      site = await LocalServerDecompressor().decompress();
      final address = await NetworkInfo().getWifiIP() ?? 'localhost';
      final handler = LocalServer(
        repository: DatabaseSourceRepository(),
        sitePath: () => site,
        logger: (message) => logger.d(message),
      ).handler;
      final server = await serve(handler, address, _port);
      logger.d('Site located at $site');
      logger.d('Serving at http://${server.address.host}:${server.port}');
      return server;
    } catch (e) {
      logger.e(e);
      DialogUtil.snackBar('解压失败');
      return null;
    }
  }
}
