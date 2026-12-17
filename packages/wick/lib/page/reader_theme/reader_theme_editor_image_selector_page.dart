import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/design/design.dart';

@RoutePage()
class ReaderThemeEditorImageSelectorPage extends StatelessWidget {
  static const _images = [
    'asset/image/kraft_paper.jpg',
    'asset/image/default_cover.jpg',
  ];

  const ReaderThemeEditorImageSelectorPage({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = switch (M3EBreakpoints.of(width)) {
      M3EWindowSize.compact => 2,
      M3EWindowSize.medium => 3,
      M3EWindowSize.expanded => 4,
    };
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: const Text(StringConfig.backgroundImage),
      ),
      body: M3EResponsiveContent(
        child: GridView.builder(
          padding: EdgeInsets.fromLTRB(
            context.m3eHorizontalPadding,
            8,
            context.m3eHorizontalPadding,
            24,
          ),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            childAspectRatio: 3 / 4,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: _images.length,
          itemBuilder: (context, index) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(M3ERadius.large),
              child: M3EInkWell(
                onTap: () => Navigator.of(context).pop(_images[index]),
                borderRadius: BorderRadius.circular(M3ERadius.large),
                child: Image.asset(
                  _images[index],
                  fit: BoxFit.cover,
                  height: double.infinity,
                  width: double.infinity,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
