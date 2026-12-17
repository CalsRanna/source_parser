import 'dart:io';

import 'package:auto_route/annotations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/design/design.dart';
import 'package:wick/util/dialog_util.dart';
import 'package:wick/view_model/file_view_model.dart';

@RoutePage()
class FileManagerPage extends StatefulWidget {
  const FileManagerPage({super.key});

  @override
  State<FileManagerPage> createState() => _FileManagerPageState();
}

class _FileManagerPageState extends State<FileManagerPage> {
  late FileViewModel fileViewModel;
  String? directory;
  List<String> paths = [];

  @override
  void initState() {
    super.initState();
    fileViewModel = GetIt.instance.get<FileViewModel>();
  }

  void enterDirectory(FileSystemEntity file) {
    if (file is Directory) {
      setState(() {
        directory = file.path;
        paths.add(directory!);
      });
    }
  }

  void navigateUp() {
    setState(() {
      paths.removeLast();
      if (paths.isEmpty) {
        directory = null;
      } else {
        directory = paths.last;
      }
    });
  }

  Future<void> openDeleteDialog(FileSystemEntity file) async {
    HapticFeedback.heavyImpact();
    final isDirectory = file is Directory;
    final result = await DialogUtil.confirm(
      '确定要删除 "${file.path}" 吗？',
      title: isDirectory ? '删除文件夹' : '删除文件',
      destructive: true,
    );
    if (result != true) return;
    file.deleteSync(recursive: true);
    if (!mounted) return;
    setState(() {});
  }

  String _formatSize(int size) {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(2)} KB';
    return '${(size / 1024 / 1024).toStringAsFixed(2)} MB';
  }

  List<FileSystemEntity> _getRootFiles() {
    try {
      final path = fileViewModel.selectedFilePath.value;
      if (path != null) return Directory(path).listSync();
      return [];
    } catch (_) {
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = directory == null ? '文件管理' : directory!.split('/').last;
    return Scaffold(
      appBar: AppBar(scrolledUnderElevation: 0, title: Text(title)),
      body: Watch((_) {
        final files = directory == null
            ? _getRootFiles()
            : Directory(directory!).listSync();
        if (files.isEmpty) {
          return const M3EEmptyState(
            title: '没有文件',
            subtitle: '当前目录下没有可展示的文件或文件夹。',
            icon: HugeIcons.strokeRoundedFolder01,
          );
        }
        return M3EResponsiveContent(
          child: GridView.builder(
            padding: EdgeInsets.fromLTRB(
              context.m3eHorizontalPadding,
              8,
              context.m3eHorizontalPadding,
              24,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.sizeOf(context).width >= 600 ? 5 : 3,
              childAspectRatio: 0.82,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: files.length,
            itemBuilder: (context, index) => _itemBuilder(files[index]),
          ),
        );
      }),
      floatingActionButton: paths.isEmpty
          ? null
          : FloatingActionButton(
              tooltip: '上一级目录',
              onPressed: navigateUp,
              child: const Icon(HugeIcons.strokeRoundedArrowUp01),
            ),
    );
  }

  Widget _itemBuilder(FileSystemEntity file) {
    final colors = context.colorScheme;
    final isDirectory = file is Directory;
    final name = file.path.split('/').last;
    return M3ESurfaceCard(
      padding: const EdgeInsets.all(12),
      radius: M3ERadius.large,
      onTap: isDirectory ? () => enterDirectory(file) : null,
      onLongPress: () => openDeleteDialog(file),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isDirectory
                ? HugeIcons.strokeRoundedFolder01
                : HugeIcons.strokeRoundedFile01,
            size: 32,
            color: isDirectory ? colors.primary : colors.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: context.textTheme.bodySmall?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (!isDirectory) ...[
            const SizedBox(height: 4),
            Text(
              _formatSize(file.statSync().size),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
