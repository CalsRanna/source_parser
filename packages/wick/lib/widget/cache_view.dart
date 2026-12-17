import 'dart:io';

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:wick/design/design.dart';

class CacheView extends StatefulWidget {
  const CacheView({super.key});

  @override
  State<CacheView> createState() => _CacheViewState();
}

class _CacheViewState extends State<CacheView> {
  late Directory directory;
  List<FileSystemEntity> files = [];
  bool isRoot = true;

  Future<void> backward() async {
    final cacheDirectory = await getApplicationCacheDirectory();
    final parent = directory.parent;
    setState(() {
      directory = directory.parent;
      files = directory.listSync();
      isRoot = parent.path == cacheDirectory.path;
    });
  }

  @override
  Widget build(BuildContext context) {
    List<Widget> actions = [];
    if (!isRoot) {
      actions = [
        IconButton(
          tooltip: '返回上级',
          onPressed: backward,
          icon: const Icon(HugeIcons.strokeRoundedArrowUp01, size: 24),
        ),
      ];
    }
    final body = files.isEmpty
        ? const M3EEmptyState(
            title: '缓存目录为空',
            subtitle: '阅读产生的缓存文件会显示在这里',
            icon: HugeIcons.strokeRoundedFolder01,
          )
        : GridView.builder(
            padding: EdgeInsets.all(context.m3eHorizontalPadding),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 140,
              childAspectRatio: 0.78,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: files.length,
            itemBuilder: (context, index) =>
                _itemBuilder(context, files[index]),
          );
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        actions: actions,
        title: const Text('缓存文件'),
      ),
      body: body,
    );
  }

  void fetchFiles() async {
    final cacheDirectory = await getApplicationCacheDirectory();
    if (!mounted) return;
    setState(() {
      directory = cacheDirectory;
      files = cacheDirectory.listSync();
    });
  }

  void forward(FileSystemEntity entity) {
    if (!isDirectory(entity)) return;
    setState(() {
      directory = Directory(entity.path);
      files = Directory(entity.path).listSync();
      isRoot = false;
    });
  }

  String getDate(FileSystemEntity entity) {
    final date = entity.statSync().changed;
    return '${date.year}/${date.month}/${date.day}';
  }

  String getName(FileSystemEntity entity) {
    return entity.path.split('/').last;
  }

  String getSize(FileSystemEntity entity) {
    final size = entity.statSync().size;
    return switch (size) {
      < 1024 => '$size Bytes',
      < 1024 * 1024 => '${(size / 1024).toStringAsFixed(2)} KB',
      _ => '${(size / 1024 / 1024).toStringAsFixed(2)} MB',
    };
  }

  @override
  void initState() {
    fetchFiles();
    super.initState();
  }

  bool isDirectory(FileSystemEntity entity) {
    final stat = entity.statSync();
    return stat.type == FileSystemEntityType.directory;
  }

  Widget _itemBuilder(BuildContext context, FileSystemEntity entity) {
    final colors = context.colorScheme;
    final directoryFlag = isDirectory(entity);
    final icon = directoryFlag
        ? HugeIcons.strokeRoundedFolder01
        : HugeIcons.strokeRoundedFile01;
    final name = getName(entity);
    final meta = directoryFlag
        ? '文件夹'
        : '${getDate(entity)} · ${getSize(entity)}';
    final subStyle = context.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return M3ESurfaceCard(
      padding: const EdgeInsets.all(12),
      radius: M3ERadius.large,
      onTap: () => forward(entity),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 32, color: colors.primary),
          const SizedBox(height: 8),
          Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: context.m3eText.titleSmallEmphasized.copyWith(
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            meta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: subStyle,
          ),
        ],
      ),
    );
  }
}
