import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/comments/domain/comments.dart';
import 'package:material_ui/material_ui.dart';

/// Removed content and unrevealed spoilers never enter the text or semantics tree.
class CommentBody extends StatelessWidget {
  final ReleaseComment comment;
  final bool revealed;
  final bool busy;
  final bool enabled;
  final VoidCallback onReveal;
  final VoidCallback? onLike;
  final VoidCallback? onReply;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;

  const CommentBody({
    required this.comment,
    required this.revealed,
    required this.busy,
    required this.enabled,
    required this.onReveal,
    required this.onLike,
    required this.onReply,
    required this.onEdit,
    required this.onRemove,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (comment.isRemoved) {
      return Text(
        comment.status == 'REMOVED_BY_MODERATOR'
            ? 'Комментарий удалён модератором'
            : 'Комментарий удалён автором',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontStyle: FontStyle.italic,
        ),
      );
    }
    final created = comment.createdAt?.toLocal();
    final avatar = comment.avatar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Row(
          spacing: 10,
          children: [
            if (avatar != null && avatar.startsWith('/'))
              ClipOval(
                child: SizedBox.square(
                  dimension: 32,
                  child: StorageNetworkImage(src: avatar),
                ),
              )
            else
              const Icon(Icons.account_circle_outlined, size: 32),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    comment.nickname ?? 'Пользователь',
                    style: theme.textTheme.titleSmall,
                  ),
                  if (created != null || comment.editedAt != null)
                    Text(
                      [
                        if (created != null)
                          '${MaterialLocalizations.of(context).formatShortDate(created)} · ${TimeOfDay.fromDateTime(created).format(context)}',
                        if (comment.editedAt != null) 'изменён',
                      ].join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (comment.hiddenBySpoiler)
          OutlinedButton.icon(
            onPressed: onReveal,
            icon: Icon(
              revealed
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
            label: Text(revealed ? 'Скрыть спойлер' : 'Показать спойлер'),
          ),
        if (!comment.hiddenBySpoiler || revealed)
          SelectionArea(child: Text(comment.displayMessage)),
        Wrap(
          spacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (busy)
              const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            Tooltip(
              message: comment.isLiked ? 'Убрать лайк' : 'Поставить лайк',
              child: TextButton.icon(
                onPressed: enabled ? onLike : null,
                icon: Icon(
                  comment.isLiked ? Icons.favorite : Icons.favorite_border,
                  size: 18,
                ),
                label: Text('${comment.likesCount}'),
              ),
            ),
            if (onReply != null)
              TextButton(
                onPressed: enabled ? onReply : null,
                child: const Text('Ответить'),
              ),
            if (onEdit != null)
              IconButton(
                tooltip: 'Редактировать',
                onPressed: enabled ? onEdit : null,
                icon: const Icon(Icons.edit_outlined),
              ),
            if (onRemove != null)
              IconButton(
                tooltip: 'Удалить комментарий',
                onPressed: enabled ? onRemove : null,
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
      ],
    );
  }
}
