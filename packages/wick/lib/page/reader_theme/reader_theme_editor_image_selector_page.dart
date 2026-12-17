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
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: const Text(StringConfig.backgroundImage),
      ),
      body: M3EResponsiveContent(
        child: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 3 / 4,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
          ),
          itemCount: _images.length,
          itemBuilder: (context, index) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(M3ERadius.large),
              child: M3EInkWell(
                onTap: () => Navigator.of(context).pop(_images[index]),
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
