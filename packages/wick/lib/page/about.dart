import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wick/design/design.dart';

@RoutePage()
class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  String version = '';

  @override
  void initState() {
    super.initState();
    _loadPackageInfo();
  }

  Future<void> _loadPackageInfo() async {
    final information = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() {
      version = '${information.version}+${information.buildNumber}';
    });
  }

  void _navigateGithub() {
    launchUrl(Uri.parse('https://github.com/CalsRanna/source_parser'));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: const Text('关于元夕'),
        actions: [
          IconButton(
            tooltip: 'GitHub 仓库',
            icon: const Icon(HugeIcons.strokeRoundedLink01),
            onPressed: _navigateGithub,
          ),
        ],
      ),
      body: SafeArea(
        child: M3EResponsiveContent(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const SizedBox(height: 24),
                M3EInkWell(
                  onLongPress: () {
                    HapticFeedback.heavyImpact();
                    context.router.maybePop(true);
                  },
                  borderRadius: BorderRadius.circular(28),
                  child: M3ESurfaceCard(
                    padding: const EdgeInsets.all(24),
                    radius: M3ERadius.extraLarge,
                    color: colors.primaryContainer,
                    child: Column(
                      children: [
                        Image.asset(
                          'asset/image/name.jpg',
                          height: 80,
                          width: 80,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '元夕',
                          style: context.m3eText.headlineMediumEmphasized
                              .copyWith(color: colors.onPrimaryContainer),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '凤箫声动，玉壶光转，一夜鱼龙舞。',
                          textAlign: TextAlign.center,
                          style: context.textTheme.bodyMedium?.copyWith(
                            color: colors.onPrimaryContainer,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                if (version.isNotEmpty)
                  M3EBadge(
                    '版本 $version',
                    tone: M3EBadgeTone.secondary,
                  ),
                const SizedBox(height: 24),
                Text(
                  '支持 Android、iOS、macOS、Linux 与 Windows 的多平台小说阅读器，通过 XPath / JSONPath 规则解析网页内容。',
                  textAlign: TextAlign.center,
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.7,
                  ),
                ),
                const SizedBox(height: 24),
                M3EExpressiveButton(
                  label: '访问 GitHub',
                  icon: HugeIcons.strokeRoundedLink01,
                  variant: M3EButtonVariant.outlined,
                  onPressed: _navigateGithub,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
