import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:signals/signals_flutter.dart';
import 'package:source_parser/component/reader/reader_controller.dart';
import 'package:source_parser/component/reader/reader_delegate.dart';
import 'package:source_parser/config/string_config.dart';
import 'package:source_parser/util/string_extension.dart';

/// 图片/漫画书源的章节阅读视图（纵向滚动，图片按宽度铺满）。
class ImageReaderView extends StatelessWidget {
  final ReaderController controller;
  const ImageReaderView({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Watch((context) {
      final images = controller.currentChapterImages.value;
      final loading = controller.imageLoading.value;
      final error = controller.imageError.value;
      final eInkMode = controller.eInkMode.value;
      final backgroundColor =
          controller.renderConfig.theme.backgroundColor.toColor() ??
              Colors.black;

      Widget content;
      if (loading && images.isEmpty) {
        content = _StatusView(
          message: eInkMode ? StringConfig.loading : '',
          showLoading: !eInkMode,
        );
      } else if (images.isEmpty) {
        content = _StatusView(
          message: error.isEmpty ? StringConfig.emptyContent : error,
          onRetry: () => controller.reloadImages(),
        );
      } else {
        content = ListView.builder(
          key: ValueKey('image-reader-${controller.chapterIndex.value}'),
          padding: EdgeInsets.zero,
          itemCount: images.length + 1,
          itemBuilder: (context, index) {
            if (index == images.length) {
              return _ChapterEndBar(controller: controller);
            }
            final image = images[index];
            return _ReaderImageItem(
              key: ObjectKey(image),
              controller: controller,
              image: image,
              eInkMode: eInkMode,
            );
          },
        );
      }

      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: backgroundColor)),
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _toggleOverlay,
                child: content,
              ),
            ),
          ],
        ),
      );
    });
  }

  void _toggleOverlay() {
    if (controller.showOverlay.value) {
      controller.hideUiOverlays();
    } else {
      controller.showUiOverlays();
    }
  }
}

class _ReaderImageItem extends StatefulWidget {
  final ReaderController controller;
  final ReaderImage image;
  final bool eInkMode;

  const _ReaderImageItem({
    super.key,
    required this.controller,
    required this.image,
    required this.eInkMode,
  });

  @override
  State<_ReaderImageItem> createState() => _ReaderImageItemState();
}

class _ReaderImageItemState extends State<_ReaderImageItem> {
  late Future<Uint8List> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.controller.loadImageBytes(widget.image);
  }

  @override
  void didUpdateWidget(covariant _ReaderImageItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        oldWidget.image != widget.image) {
      _future = widget.controller.loadImageBytes(widget.image);
    }
  }

  void _retry() {
    widget.controller.invalidateImage(widget.image);
    setState(() {
      _future = widget.controller.loadImageBytes(
        widget.image,
        reacquire: true,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _ImagePlaceholder(eInkMode: widget.eInkMode);
        }
        final bytes = snapshot.data;
        if (snapshot.hasError || bytes == null || bytes.isEmpty) {
          return _ImageError(onRetry: _retry);
        }
        return Image.memory(
          bytes,
          fit: BoxFit.fitWidth,
          width: double.infinity,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          errorBuilder: (context, error, stackTrace) {
            return _ImageError(onRetry: _retry);
          },
        );
      },
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  final bool eInkMode;
  const _ImagePlaceholder({required this.eInkMode});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 320,
      child: Center(
        child: eInkMode
            ? const Text(StringConfig.loading)
            : const CircularProgressIndicator(),
      ),
    );
  }
}

class _ImageError extends StatelessWidget {
  final VoidCallback onRetry;
  const _ImageError({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 200,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.broken_image_outlined),
            const SizedBox(height: 8),
            const Text(StringConfig.loadingFailed),
            const SizedBox(height: 8),
            TextButton(onPressed: onRetry, child: const Text('重试')),
          ],
        ),
      ),
    );
  }
}

class _StatusView extends StatelessWidget {
  final String message;
  final bool showLoading;
  final VoidCallback? onRetry;

  const _StatusView({
    required this.message,
    this.showLoading = false,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showLoading) const CircularProgressIndicator(),
          if (message.isNotEmpty) ...[
            if (showLoading) const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(message, textAlign: TextAlign.center),
            ),
          ],
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: onRetry,
              child: const Text('重试'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChapterEndBar extends StatelessWidget {
  final ReaderController controller;
  const _ChapterEndBar({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Watch((context) {
      final index = controller.chapterIndex.value;
      final total = controller.totalChapterCount;
      final name = index >= 0 && index < total
          ? controller.delegate.getChapterName(index)
          : '';
      final canPrevious = index > 0;
      final canNext = index + 1 < total;
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
          child: Column(
            children: [
              Text(
                name,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 16,
                children: [
                  TextButton.icon(
                    onPressed: canPrevious ? controller.previousChapter : null,
                    icon: const Icon(Icons.arrow_back),
                    label: const Text(StringConfig.previousChapter),
                  ),
                  TextButton.icon(
                    onPressed: canNext ? controller.nextChapter : null,
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text(StringConfig.nextChapter),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    });
  }
}
