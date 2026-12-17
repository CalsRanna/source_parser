import 'package:flutter/material.dart';

import '../components/m3e_ink_well.dart';
import '../foundation/m3e_context_ext.dart';
import '../foundation/m3e_shapes.dart';

class M3EBookAction {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool danger;

  const M3EBookAction({
    required this.icon,
    required this.label,
    this.onTap,
    this.danger = false,
  });
}

/// 统一的书籍操作 ModalBottomSheet（本地书架与云阅读复用）。
class M3EBookActionSheet extends StatelessWidget {
  final String title;
  final String? author;
  final String? subtitle;
  final Widget? cover;
  final List<M3EBookAction> actions;

  const M3EBookActionSheet({
    super.key,
    required this.title,
    this.author,
    this.subtitle,
    this.cover,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final motion = context.m3eMotion;
    final meta = [
      if (author != null && author!.isNotEmpty) author!,
      if (subtitle != null && subtitle!.isNotEmpty) subtitle!,
    ].join(' · ');

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (cover != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(M3ERadius.medium),
                    child: SizedBox(width: 56, height: 75, child: cover),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.m3eText.titleMediumEmphasized.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                      if (meta.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          meta,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                mainAxisExtent:
                    76 *
                    MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0),
              ),
              children: [
                for (final action in actions)
                  _ActionTile(action: action, eInk: motion.eInk),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final M3EBookAction action;
  final bool eInk;

  const _ActionTile({required this.action, required this.eInk});

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final bg = action.danger
        ? colors.errorContainer
        : (eInk ? colors.surface : colors.surfaceContainerHigh);
    final fg = action.danger
        ? colors.onErrorContainer
        : colors.onSurfaceVariant;
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: eInk ? BorderSide(color: colors.outline) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: M3EInkWell(
        onTap: () {
          Navigator.of(context).pop();
          action.onTap?.call();
        },
        borderRadius: BorderRadius.circular(M3ERadius.large),
        stateLayerColor: fg,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(action.icon, size: 24, color: fg),
            const SizedBox(height: 6),
            Text(
              action.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.m3eText.labelMediumEmphasized.copyWith(color: fg),
            ),
          ],
        ),
      ),
    );
  }
}
