import 'package:flutter/material.dart';
import 'package:wick/component/reader/layout/reader_page_text_builder.dart';
import 'package:wick/component/reader/layout/reader_render_config.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/schema/theme.dart' as schema;
import 'package:wick/util/string_extension.dart';
import 'package:wick/widget/loading.dart';

class ReaderContentView extends StatelessWidget {
  final int? battery;
  final String contentText;
  final String headerText;
  final String pageProgressText;
  final bool isLoading;
  final bool isFirstPage;
  final bool selectionEnabled;
  final ReaderRenderConfig renderConfig;
  final String? errorText;
  final VoidCallback? onRetry;

  const ReaderContentView({
    super.key,
    this.battery,
    required this.contentText,
    required this.headerText,
    required this.pageProgressText,
    required this.isFirstPage,
    required this.renderConfig,
    this.selectionEnabled = false,
  })  : isLoading = false,
        errorText = null,
        onRetry = null;

  const ReaderContentView.error({
    super.key,
    required this.renderConfig,
    required this.errorText,
    this.onRetry,
  })  : battery = null,
        contentText = '',
        headerText = StringConfig.loadingFailed,
        pageProgressText = '',
        isLoading = false,
        isFirstPage = false,
        selectionEnabled = false;

  const ReaderContentView.loading({
    super.key,
    required this.renderConfig,
  })  : battery = null,
        contentText = '',
        headerText = StringConfig.loading,
        pageProgressText = '',
        isLoading = true,
        isFirstPage = false,
        selectionEnabled = false,
        errorText = null,
        onRetry = null;

  @override
  Widget build(BuildContext context) {
    var theme = renderConfig.theme;
    var background = _buildBackground(theme);
    var content = _buildContent(theme);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(children: [background, content]),
    );
  }

  Widget _buildBackground(schema.Theme theme) {
    var backgroundContainer = _buildBackgroundContainer(theme.backgroundColor);
    var backgroundImage = _buildBackgroundImage(theme.backgroundImage);
    return Stack(children: [backgroundContainer, backgroundImage]);
  }

  Widget _buildBackgroundContainer(String backgroundColorHex) {
    return Container(
      color: backgroundColorHex.toColor(),
      height: double.infinity,
      width: double.infinity,
    );
  }

  Widget _buildBackgroundImage(String backgroundImage) {
    if (backgroundImage.isEmpty) return const SizedBox();
    return Image.asset(
      backgroundImage,
      fit: BoxFit.cover,
      height: double.infinity,
      width: double.infinity,
    );
  }

  Widget _buildContent(schema.Theme theme) {
    var header = _Header(
      text: headerText,
      renderConfig: renderConfig,
      theme: theme,
    );
    Widget contentWidget = _Content(
      content: contentText,
      theme: theme,
      renderConfig: renderConfig,
      isLoading: isLoading,
      isFirstPage: isFirstPage,
      selectionEnabled: selectionEnabled,
      errorMessage: errorText,
      onRetry: onRetry,
    );
    var footer = _Footer(
      battery: battery,
      pageProgressText: pageProgressText,
      renderConfig: renderConfig,
      theme: theme,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [header, Expanded(child: contentWidget), footer],
    );
  }
}

class _Battery extends StatelessWidget {
  final int battery;
  final Size size;
  const _Battery({required this.battery, required this.size});

  @override
  Widget build(BuildContext context) {
    final materialTheme = Theme.of(context);
    final colorScheme = materialTheme.colorScheme;
    final primary = colorScheme.primary;
    final onBackground = colorScheme.outline;
    var height = size.height;
    var width = size.width;
    var innerContainer = Container(
      // ignore: wick_design_lint/design_no_alpha_color
      color: primary.withValues(alpha: 0.5),
      height: height,
      width: width * (battery / 100),
    );
    var outerContainer = Container(
      alignment: Alignment.centerLeft,
      // ignore: wick_design_lint/design_no_alpha_color
      color: onBackground.withValues(alpha: 0.25),
      height: height,
      width: width,
      child: innerContainer,
    );
    var body = ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: outerContainer,
    );
    const borderRadius = BorderRadius.only(
      topRight: Radius.circular(1),
      bottomRight: Radius.circular(1),
    );
    var capDecoration = BoxDecoration(
      borderRadius: borderRadius,
      // ignore: wick_design_lint/design_no_alpha_color
      color: onBackground.withValues(alpha: 0.25),
    );
    var cap = Container(
      decoration: capDecoration,
      height: height / 2,
      width: 1,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [body, cap],
    );
  }
}

class _Content extends StatelessWidget {
  final String content;
  final schema.Theme theme;
  final ReaderRenderConfig renderConfig;
  final bool isFirstPage;
  final bool isLoading;
  final bool selectionEnabled;
  final String? errorMessage;
  final VoidCallback? onRetry;

  const _Content({
    required this.content,
    required this.theme,
    required this.renderConfig,
    required this.isFirstPage,
    required this.isLoading,
    required this.selectionEnabled,
    this.errorMessage,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: LoadingIndicator());
    }

    if (errorMessage != null) {
      // ignore: wick_design_lint/design_no_raw_text_style
      var textStyle = TextStyle(
        color: theme.contentColor.toColor(),
        fontSize: theme.contentFontSize,
        leadingDistribution: TextLeadingDistribution.even,
      );
      var text = Text(
        errorMessage!.isEmpty ? StringConfig.loadingFailed : errorMessage!,
        style: textStyle,
        locale: renderConfig.locale,
        textDirection: renderConfig.textDirection,
        textHeightBehavior: renderConfig.textHeightBehavior,
        textScaler: renderConfig.textScaler,
        textWidthBasis: renderConfig.textWidthBasis,
      );
      if (onRetry == null) return Center(child: text);
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            text,
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text(StringConfig.retry),
            ),
          ],
        ),
      );
    }

    if (content.isEmpty) {
      return const SizedBox();
    }

    final textBuilder = ReaderPageTextBuilder(renderConfig: renderConfig);
    final richText = Builder(
      builder: (context) {
        return RichText(
          overflow: TextOverflow.clip,
          textAlign: TextAlign.start,
          textDirection: renderConfig.textDirection,
          locale: renderConfig.locale,
          textScaler: renderConfig.textScaler,
          textWidthBasis: renderConfig.textWidthBasis,
          textHeightBehavior: renderConfig.textHeightBehavior,
          selectionColor: Theme.of(context).textSelectionTheme.selectionColor ??
              const Color(0x666694E8),
          selectionRegistrar:
              selectionEnabled ? SelectionContainer.maybeOf(context) : null,
          text: textBuilder.buildTextSpan(
            content,
            isFirstPage: isFirstPage,
          ),
        );
      },
    );
    final contentView =
        selectionEnabled ? SelectionArea(child: richText) : richText;
    return Padding(
      padding: _getPadding(),
      child: SizedBox.expand(child: contentView),
    );
  }

  EdgeInsets _getPadding() {
    return EdgeInsets.only(
      bottom: theme.contentPaddingBottom,
      left: theme.contentPaddingLeft,
      right: theme.contentPaddingRight,
      top: theme.contentPaddingTop,
    );
  }
}

class _Footer extends StatelessWidget {
  final int? battery;
  final String pageProgressText;
  final ReaderRenderConfig renderConfig;
  final schema.Theme theme;

  const _Footer({
    this.battery,
    required this.pageProgressText,
    required this.renderConfig,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    var children = [
      Text(
        pageProgressText,
        maxLines: 1,
        softWrap: false,
        style: _getStyle(),
        locale: renderConfig.locale,
        textDirection: renderConfig.textDirection,
        textHeightBehavior: renderConfig.textHeightBehavior,
        textScaler: renderConfig.textScaler,
        textWidthBasis: renderConfig.textWidthBasis,
      ),
      const Spacer(),
      _buildTime(),
      const SizedBox(width: 4),
      _buildBattery(),
    ];
    var row = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: children,
    );
    return Padding(padding: _getPadding(), child: row);
  }

  Widget _buildBattery() {
    if (battery == null) return const SizedBox();
    var height = theme.footerFontSize * theme.footerHeight;
    var width = height * 2;
    return _Battery(battery: battery!, size: Size(width, height));
  }

  Widget _buildTime() {
    var time = DateTime.now().toString().substring(11, 16);
    return Text(
      time,
      maxLines: 1,
      softWrap: false,
      style: _getStyle(),
      locale: renderConfig.locale,
      textDirection: renderConfig.textDirection,
      textHeightBehavior: renderConfig.textHeightBehavior,
      textScaler: renderConfig.textScaler,
      textWidthBasis: renderConfig.textWidthBasis,
    );
  }

  EdgeInsets _getPadding() {
    return EdgeInsets.only(
      bottom: theme.footerPaddingBottom,
      left: theme.footerPaddingLeft,
      right: theme.footerPaddingRight,
      top: theme.footerPaddingTop,
    );
  }

  TextStyle _getStyle() {
    // ignore: wick_design_lint/design_no_raw_text_style
    return TextStyle(
      color: theme.footerColor.toColor(),
      decoration: TextDecoration.none,
      fontSize: theme.footerFontSize,
      fontWeight: FontWeight.values[theme.footerFontWeight],
      height: theme.footerHeight,
      leadingDistribution: TextLeadingDistribution.even,
      letterSpacing: theme.footerLetterSpacing,
      wordSpacing: theme.footerWordSpacing,
    );
  }
}

class _Header extends StatelessWidget {
  final String text;
  final ReaderRenderConfig renderConfig;
  final schema.Theme theme;

  const _Header({
    required this.text,
    required this.renderConfig,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: _getPadding(),
      child: Text(
        text,
        style: _getStyle(),
        textAlign: TextAlign.start,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        softWrap: false,
        locale: renderConfig.locale,
        textDirection: renderConfig.textDirection,
        textHeightBehavior: renderConfig.textHeightBehavior,
        textScaler: renderConfig.textScaler,
        textWidthBasis: renderConfig.textWidthBasis,
      ),
    );
  }

  EdgeInsets _getPadding() {
    return EdgeInsets.only(
      bottom: theme.headerPaddingBottom,
      left: theme.headerPaddingLeft,
      right: theme.headerPaddingRight,
      top: theme.headerPaddingTop,
    );
  }

  TextStyle _getStyle() {
    // ignore: wick_design_lint/design_no_raw_text_style
    return TextStyle(
      color: theme.headerColor.toColor(),
      decoration: TextDecoration.none,
      fontSize: theme.headerFontSize,
      fontWeight: FontWeight.values[theme.headerFontWeight],
      height: theme.headerHeight,
      leadingDistribution: TextLeadingDistribution.even,
      letterSpacing: theme.headerLetterSpacing,
      wordSpacing: theme.headerWordSpacing,
    );
  }
}
