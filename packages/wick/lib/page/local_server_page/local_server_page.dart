import 'dart:async';
import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/local_server_page/local_server_view_model.dart';
import 'package:wick/util/dialog_util.dart';

@RoutePage()
class LocalServerPage extends StatefulWidget {
  const LocalServerPage({super.key});

  @override
  State<LocalServerPage> createState() => _SourceServerPageState();
}

class _SourceServerPageState extends State<LocalServerPage> {
  bool connected = false;
  bool running = false;
  HttpServer? server;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final String title;
    final String subtitle;
    if (!connected) {
      title = '未连接到 Wi-Fi 网络';
      subtitle = '连接局域网 Wi-Fi 或以太网后，即可开启本地服务器与电脑共享书源。';
    } else if (running && server != null) {
      title = '服务器运行中';
      subtitle = '在电脑浏览器访问：\nhttp://${server!.address.host}:${server!.port}';
    } else {
      title = '本地服务器已停止';
      subtitle = '打开开关后，可通过局域网电脑访问本地书源与静态页面。';
    }
    return PopScope(
      canPop: !running,
      onPopInvokedWithResult: (_, _) => handlePop(),
      child: Scaffold(
        appBar: AppBar(
          scrolledUnderElevation: 0,
          title: const Text(StringConfig.localServer),
        ),
        body: SafeArea(
          child: M3EResponsiveContent(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      M3EShapeAvatar(
                        shape: running
                            ? M3EExpressiveShape.sunny
                            : M3EExpressiveShape.clover,
                        icon: running
                            ? HugeIcons.strokeRoundedCloudServer
                            : HugeIcons.strokeRoundedGlobe,
                        size: 96,
                        backgroundColor: running
                            ? colors.primaryContainer
                            : colors.secondaryContainer,
                        foregroundColor: running
                            ? colors.onPrimaryContainer
                            : colors.onSecondaryContainer,
                      ),
                      const SizedBox(height: 24),
                      M3EBadge(
                        running ? '运行中' : (connected ? '已就绪' : '离线'),
                        tone: running
                            ? M3EBadgeTone.primary
                            : M3EBadgeTone.neutral,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: context.m3eText.headlineSmallEmphasized.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: 24),
                      M3ESurfaceCard(
                        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                        radius: M3ERadius.largeIncreased,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              running
                                  ? HugeIcons.strokeRoundedPlayCircle
                                  : HugeIcons.strokeRoundedStop,
                              size: 20,
                              color: colors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              '本地服务器',
                              style: context.m3eText.titleMediumEmphasized
                                  .copyWith(color: colors.onSurface),
                            ),
                            const SizedBox(width: 12),
                            Switch(
                              value: running,
                              onChanged: connected ? toggleServer : null,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void handlePop() {
    if (!running) return;
    DialogUtil.snackBar('请先关闭本地服务器');
  }

  @override
  void initState() {
    super.initState();
    _listenConnection();
  }

  Future<void> startServer() async {
    server = await LocalSourceViewModel().serving();
    if (mounted) setState(() {});
  }

  Future<void> stopServer() async {
    await server?.close(force: true);
    server = null;
    if (mounted) setState(() {});
  }

  Future<void> toggleServer(bool value) async {
    if (!connected) return;
    setState(() => running = value);
    if (value) {
      await startServer();
    } else {
      await stopServer();
    }
  }

  Future<void> _listenConnection() async {
    final connectivity = Connectivity();
    connectivity.onConnectivityChanged.listen((result) {
      if (!mounted) return;
      setState(() {
        connected =
            result.contains(ConnectivityResult.wifi) ||
            result.contains(ConnectivityResult.ethernet);
      });
    });
    final result = await connectivity.checkConnectivity();
    if (!mounted) return;
    setState(() {
      connected =
          result.contains(ConnectivityResult.wifi) ||
          result.contains(ConnectivityResult.ethernet);
    });
  }
}
