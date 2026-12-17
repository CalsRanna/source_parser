import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:source_parser/legado/legado_source_engine.dart';

class BookCover extends StatefulWidget {
  final double borderRadius;
  final double height;
  final double width;
  final String url;

  const BookCover({
    super.key,
    this.borderRadius = 4,
    this.height = 96,
    this.width = 72,
    required this.url,
  });

  @override
  State<BookCover> createState() => _BookCoverState();
}

class _BookCoverState extends State<BookCover> {
  Future<Uint8List?>? _decodedFuture;

  @override
  void initState() {
    super.initState();
    _prepareDecoder();
  }

  @override
  void didUpdateWidget(covariant BookCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    final url = widget.url.trim();
    if (oldWidget.url != widget.url ||
        (_decodedFuture == null &&
            url.isNotEmpty &&
            LegadoSourceEngine.instance.hasCoverDecoder(url))) {
      _prepareDecoder();
    }
  }

  void _prepareDecoder() {
    final url = widget.url.trim();
    final engine = LegadoSourceEngine.instance;
    if (url.isNotEmpty && engine.hasCoverDecoder(url)) {
      _decodedFuture = engine.loadCoverBytes(url);
    } else {
      _decodedFuture = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final defaultCover = Image.asset(
      'asset/image/default_cover.jpg',
      fit: BoxFit.cover,
    );
    final Widget image;
    if (_decodedFuture != null) {
      image = FutureBuilder<Uint8List?>(
        future: _decodedFuture,
        builder: (context, snapshot) {
          final bytes = snapshot.data;
          if (snapshot.hasData && bytes != null && bytes.isNotEmpty) {
            return Image.memory(
              bytes,
              errorBuilder: (context, error, stackTrace) => defaultCover,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              height: widget.height,
              width: widget.width,
            );
          }
          return defaultCover;
        },
      );
    } else {
      image = CachedNetworkImage(
        errorWidget: (context, url, error) => defaultCover,
        fit: BoxFit.cover,
        height: widget.height,
        imageUrl: widget.url,
        placeholder: (context, url) => defaultCover,
        width: widget.width,
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: image,
    );
  }
}
