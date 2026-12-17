import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/page/home/bookshelf_view/bookshelf_remove_book_dialog.dart';
import 'package:wick/widget/book_cover.dart';

class BookshelfBottomSheet extends StatefulWidget {
  final BookEntity book;
  final void Function()? onArchive;
  final void Function()? onCache;
  final void Function()? onClearCache;
  final void Function()? onCoverSelect;
  final void Function()? onDestroyed;
  final void Function()? onDetail;

  const BookshelfBottomSheet({
    super.key,
    required this.book,
    this.onArchive,
    this.onCache,
    this.onClearCache,
    this.onCoverSelect,
    this.onDestroyed,
    this.onDetail,
  });

  @override
  State<BookshelfBottomSheet> createState() => _BookBottomSheet();
}

class _BookBottomSheet extends State<BookshelfBottomSheet> {
  var isArchived = false;

  @override
  Widget build(BuildContext context) {
    final subtitle = _buildSpan();
    return M3EBookActionSheet(
      title: widget.book.name,
      author: widget.book.author,
      subtitle: subtitle,
      cover: BookCover(url: widget.book.cover, width: 56, height: 75),
      actions: [
        M3EBookAction(
          icon: HugeIcons.strokeRoundedInformationCircle,
          label: '详情',
          onTap: widget.onDetail,
        ),
        M3EBookAction(
          icon: HugeIcons.strokeRoundedImage02,
          label: '更改封面',
          onTap: widget.onCoverSelect,
        ),
        M3EBookAction(
          icon: isArchived
              ? HugeIcons.strokeRoundedArchive02
              : HugeIcons.strokeRoundedQuillWrite01,
          label: isArchived ? '已完结' : '连载中',
          onTap: _archiveBook,
        ),
        M3EBookAction(
          icon: HugeIcons.strokeRoundedDownload04,
          label: '缓存',
          onTap: widget.onCache,
        ),
        M3EBookAction(
          icon: HugeIcons.strokeRoundedClean,
          label: '清除缓存',
          onTap: widget.onClearCache,
        ),
        M3EBookAction(
          icon: HugeIcons.strokeRoundedDelete02,
          label: '移出书架',
          danger: true,
          onTap: _openRemoveDialog,
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    isArchived = widget.book.archive;
  }

  void _archiveBook() {
    widget.onArchive?.call();
    if (!mounted) return;
    setState(() {
      isArchived = !isArchived;
    });
  }

  String _buildSpan() {
    final spans = <String>[];
    if (widget.book.category.isNotEmpty) {
      spans.add(widget.book.category);
    }
    if (widget.book.status.isNotEmpty) {
      spans.add(widget.book.status);
    }
    return spans.join(' · ');
  }

  void _openRemoveDialog() {
    var dialog = BookshelfRemoveBookDialog(
      book: widget.book,
      onConfirmed: widget.onDestroyed,
    );
    showDialog(builder: (_) => dialog, context: context);
  }
}
