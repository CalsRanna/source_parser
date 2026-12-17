import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/model/book_entity.dart';

class BookshelfRemoveBookDialog extends StatelessWidget {
  final BookEntity book;
  final void Function()? onConfirmed;
  const BookshelfRemoveBookDialog({
    super.key,
    required this.book,
    this.onConfirmed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      icon: Icon(
        HugeIcons.strokeRoundedDelete02,
        size: 28,
        color: colors.error,
      ),
      title: const Text('移出书架'),
      content: Text('确认将《${book.name}》移出书架？'),
      actions: [
        TextButton(
          onPressed: () => cancel(context),
          child: const Text('取消'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: colors.error,
            foregroundColor: colors.onError,
          ),
          onPressed: () => confirm(context),
          child: const Text('确认移除'),
        ),
      ],
    );
  }

  void cancel(BuildContext context) {
    Navigator.of(context).pop();
  }

  void confirm(BuildContext context) async {
    Navigator.of(context).pop();
    onConfirmed?.call();
  }
}
