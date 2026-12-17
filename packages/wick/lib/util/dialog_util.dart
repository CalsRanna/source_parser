import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:wick/design/design.dart';
import 'package:wick/router/router.dart';

/// A utility class for displaying various UI components such as dialogs, bottom sheets, and snack bars.
class DialogUtil {
  static Future<bool?> confirm(
    String message, {
    String? title,
    bool destructive = false,
  }) async {
    final context = globalKey.currentContext!;
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final cancel = TextButton(
      onPressed: () => Navigator.of(context).pop(false),
      child: const Text('取消'),
    );
    final confirmButton = FilledButton(
      style: destructive
          ? FilledButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: colors.onError,
            )
          : null,
      onPressed: () => Navigator.of(context).pop(true),
      child: const Text('确定'),
    );
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          destructive
              ? HugeIcons.strokeRoundedAlert02
              : HugeIcons.strokeRoundedAlertCircle,
          size: 28,
          color: destructive ? colors.error : colors.primary,
        ),
        title: title != null
            ? Text(
                title,
                style: Theme.of(
                  dialogContext,
                ).extension<M3ETypography>()?.headlineSmallEmphasized,
              )
            : null,
        content: Text(message, style: textTheme.bodyMedium),
        actions: [cancel, confirmButton],
      ),
    );
  }

  static void dismiss() {
    Navigator.of(globalKey.currentContext!).pop();
  }

  static void loading({String? message}) {
    final context = globalKey.currentContext!;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final colors = Theme.of(dialogContext).colorScheme;
        return Dialog(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const M3ELoadingIndicator(size: 48),
                const SizedBox(height: 16),
                Text(
                  message ?? '加载中…',
                  style: Theme.of(dialogContext).textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static void openBottomSheet(Widget child) {
    showModalBottomSheet(
      builder: (context) => child,
      context: globalKey.currentContext!,
      showDragHandle: true,
      isScrollControlled: true,
    );
  }

  static void openDialog(Widget child, {bool barrierDismissible = true}) {
    showDialog(
      barrierDismissible: barrierDismissible,
      builder: (context) => child,
      context: globalKey.currentContext!,
    );
  }

  static void snackBar(String message) {
    final context = globalKey.currentContext!;
    final messenger = ScaffoldMessenger.of(context);
    final snackBar = SnackBar(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: Text(message),
      duration: const Duration(seconds: 1),
    );
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(snackBar);
  }
}
