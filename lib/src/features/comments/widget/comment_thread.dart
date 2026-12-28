import 'package:aniliberty_multiplatform/src/features/comments/domain/comments.dart';

/// Keeps the page cursor separate from the newest local reply. Posting a
/// reply before loading older pages must not skip the intervening messages.
final class CommentThread {
  ReleaseComment root;
  final Map<String, ReleaseComment> _loaded;
  final _posted = <String, ReleaseComment>{};
  int count;
  bool expanded = false;
  bool loading = false;
  String? error;
  String? cursor;
  bool hasMore;

  CommentThread(this.root)
    : _loaded = {for (final reply in root.replies) reply.id: reply},
      count = root.repliesCount,
      cursor = root.replies.lastOrNull?.id,
      hasMore = root.repliesCount > root.replies.length {
    if (_loaded.length > count) count = _loaded.length;
  }

  Iterable<ReleaseComment> get replies =>
      _loaded.values.followedBy(_posted.values);

  void appendPage(CommentsPage page) {
    for (final item in page.items) {
      _loaded.putIfAbsent(item.id, () => _posted.remove(item.id) ?? item);
    }
    cursor = page.nextCursor;
    hasMore = page.hasMore;
    if (!hasMore || count < replies.length) count = replies.length;
  }

  void addReply(ReleaseComment reply) {
    expanded = true;
    if (_loaded.containsKey(reply.id) || _posted.containsKey(reply.id)) return;
    count++;
    _posted[reply.id] = reply;
  }

  void replace(ReleaseComment item) {
    if (item.id == root.id) {
      root = item;
    } else if (_posted.containsKey(item.id)) {
      _posted[item.id] = item;
    } else {
      _loaded[item.id] = item;
    }
  }

  String mentionFor(ReleaseComment target, int? viewerId) {
    final nickname = target.nickname?.trim() ?? '';
    if (target.id == root.id ||
        target.authorId == viewerId ||
        nickname.isEmpty) {
      return '';
    }
    if (nickname.contains(']') || nickname.contains('\n')) return '$nickname, ';
    return '@[$nickname], ';
  }
}
