import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/page/cloud_reader/cloud_reader_setting_view_model.dart';

@RoutePage()
class CloudReaderSettingPage extends StatefulWidget {
  const CloudReaderSettingPage({super.key});

  @override
  State<CloudReaderSettingPage> createState() => _CloudReaderSettingPageState();
}

class _CloudReaderSettingPageState extends State<CloudReaderSettingPage> {
  final viewModel = GetIt.instance.get<CloudReaderSettingViewModel>();
  late final serverUrlController = TextEditingController();
  late final usernameController = TextEditingController();
  late final passwordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    viewModel.initSignals().then((_) {
      if (!mounted) return;
      serverUrlController.text = viewModel.serverUrl.value;
      usernameController.text = viewModel.username.value;
      passwordController.text = viewModel.password.value;
    });
  }

  @override
  void dispose() {
    serverUrlController.dispose();
    usernameController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    await viewModel.saveServerUrl(serverUrlController.text.trim());
    await viewModel.testConnection();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: const Text('云阅读设置'),
      ),
      body: Watch(
        (context) => SafeArea(
          child: M3EResponsiveContent(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                context.m3eHorizontalPadding,
                8,
                context.m3eHorizontalPadding,
                24,
              ),
              children: [
                M3ESurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            HugeIcons.strokeRoundedCloudServer,
                            size: 18,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '服务器',
                            style: context.m3eText.labelLargeEmphasized
                                .copyWith(color: colors.primary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: serverUrlController,
                        decoration: const InputDecoration(
                          labelText: '服务器地址',
                          hintText: 'http://43.139.61.244:4396',
                        ),
                        onChanged: (value) => viewModel.serverUrl.value = value,
                      ),
                      const SizedBox(height: 12),
                      M3EExpressiveButton(
                        label: viewModel.isTesting.value ? '正在测试…' : '测试连接',
                        icon: HugeIcons.strokeRoundedLink01,
                        variant: M3EButtonVariant.tonal,
                        expanded: true,
                        onPressed: viewModel.isTesting.value
                            ? null
                            : _testConnection,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                M3ESurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            HugeIcons.strokeRoundedUserCircle,
                            size: 18,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '账户',
                            style: context.m3eText.labelLargeEmphasized
                                .copyWith(color: colors.primary),
                          ),
                          const Spacer(),
                          M3EBadge(
                            viewModel.isLoggedIn.value ? '已登录' : '未登录',
                            tone: viewModel.isLoggedIn.value
                                ? M3EBadgeTone.primary
                                : M3EBadgeTone.neutral,
                            tiny: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: usernameController,
                        decoration: const InputDecoration(labelText: '用户名'),
                        onChanged: (value) => viewModel.username.value = value,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: passwordController,
                        obscureText: true,
                        decoration: const InputDecoration(labelText: '密码'),
                        onChanged: (value) => viewModel.password.value = value,
                      ),
                      const SizedBox(height: 12),
                      if (viewModel.isLoggedIn.value)
                        M3EExpressiveButton(
                          label: '登出',
                          icon: HugeIcons.strokeRoundedLogout01,
                          variant: M3EButtonVariant.outlined,
                          expanded: true,
                          onPressed: viewModel.logout,
                        )
                      else
                        M3EExpressiveButton(
                          label: '登录',
                          icon: HugeIcons.strokeRoundedLogin03,
                          expanded: true,
                          onPressed: viewModel.login,
                        ),
                    ],
                  ),
                ),
                if (viewModel.message.value.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  M3EBadge(
                    viewModel.message.value,
                    tone: viewModel.message.value.contains('成功')
                        ? M3EBadgeTone.primary
                        : M3EBadgeTone.error,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
