import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/comments/domain/comments.dart';
import 'package:aniliberty_multiplatform/src/features/comments/widget/comment_body.dart';
import 'package:aniliberty_multiplatform/src/features/comments/widget/comment_editor.dart';
import 'package:aniliberty_multiplatform/src/features/comments/widget/comment_thread.dart';
import 'package:aniliberty_multiplatform/src/features/profile/profile.dart';
import 'package:material_ui/material_ui.dart';

class CommentsScreen extends StatelessWidget {
  final int releaseId;
  final bool closed;

  const CommentsScreen({
    required this.releaseId,
    required this.closed,
    super.key,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Комментарии')),
    body: SafeArea(
      child: AuthStateBuilder(
        builder: (context, auth, _) {
          if (auth.isUnauthenticated) {
            return _Discussion(
              key: ValueKey(releaseId),
              releaseId: releaseId,
              closed: closed,
              guest: true,
            );
          }
          if (!auth.isAuthenticated) {
            return const Center(child: CircularProgressIndicator());
          }
          return ProfileScope(
            unauthenticated: (_) =>
                const Center(child: CircularProgressIndicator()),
            authenticated: (_) => ProfileStateBuilder(
              builder: (context, state, _) {
                final viewer = state.profileOrNull;
                return _Discussion(
                  key: ValueKey((releaseId, ProfileScope.profileSMOf(context))),
                  releaseId: releaseId,
                  closed: closed,
                  guest: false,
                  viewerId: viewer?.id,
                  banned: viewer?.isBanned ?? false,
                  newAccount: viewer?.isNew ?? false,
                  profileError: state.isError,
                );
              },
            ),
          );
        },
      ),
    ),
  );
}

class _Discussion extends StatefulWidget {
  final int releaseId;
  final bool closed;
  final bool guest;
  final int? viewerId;
  final bool banned;
  final bool newAccount;
  final bool profileError;

  const _Discussion({
    required this.releaseId,
    required this.closed,
    required this.guest,
    required super.key,
    this.viewerId,
    this.banned = false,
    this.newAccount = false,
    this.profileError = false,
  });

  @override
  State<_Discussion> createState() => _DiscussionState();
}

typedef _Draft = ({
  CommentThread? thread,
  ReleaseComment? reply,
  ReleaseComment? edit,
});

class _DiscussionState extends State<_Discussion> {
  late final ICommentsRepository _repository;
  final _threads = <CommentThread>[];
  final _revealed = <String>{};
  final _scroll = ScrollController();
  bool _loading = false;
  bool _refreshFailed = false;
  String? _nextCursor;
  String? _loadError;
  int? _total;

  String? _busyId;
  _Draft? _draft;
  String? _writeError;
  bool _sending = false;
  Timer? _timer;
  int _cooldown = 0;

  bool get _enabled =>
      !_loading &&
      _busyId == null &&
      _draft == null &&
      !widget.banned &&
      !widget.newAccount &&
      (widget.guest || widget.viewerId != null);

  @override
  void initState() {
    super.initState();
    _repository = AuthScope.containerOf(
      context,
      listen: false,
    ).createComments();
    unawaited(_load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  String _message(Object error) => error is CommentsException
      ? error.userMessage
      : 'Не удалось выполнить запрос. Попробуйте ещё раз.';

  Future<void> _load({bool refresh = false}) async {
    if (_loading || _busyId != null || _draft != null) return;
    final cursor = refresh ? null : _nextCursor;
    setState(() {
      _loading = true;
      _loadError = null;
      _refreshFailed = false;
    });
    try {
      final page = await _repository.load(widget.releaseId, cursor: cursor);
      if (!mounted) return;
      setState(() {
        if (refresh) {
          _threads.clear();
          _revealed.clear();
        }
        final existing = _threads.map((thread) => thread.root.id).toSet();
        for (final item in page.items) {
          if (existing.add(item.id)) _threads.add(CommentThread(item));
        }
        _nextCursor = page.nextCursor;
        _total = page.commentsCount ?? _total;
        _loading = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = _message(error);
        _refreshFailed = refresh;
        _loading = false;
      });
    }
  }

  Future<void> _loadReplies(CommentThread thread) async {
    if (thread.loading || !thread.hasMore) return;
    setState(() {
      thread
        ..loading = true
        ..error = null;
    });
    try {
      final page = await _repository.replies(
        widget.releaseId,
        thread.root.id,
        cursor: thread.cursor,
      );
      if (!mounted || !_threads.contains(thread)) return;
      setState(() {
        thread
          ..appendPage(page)
          ..loading = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        thread
          ..error = _message(error)
          ..loading = false;
      });
    }
  }

  void _toggleReplies(CommentThread thread) {
    setState(() => thread.expanded = !thread.expanded);
    if (thread.expanded && thread.replies.isEmpty) {
      unawaited(_loadReplies(thread));
    }
  }

  void _login() => AuthScope.containerOf(
    context,
    listen: false,
  ).navigationInteractor.openLogin();

  Future<void> _change(
    CommentThread thread,
    ReleaseComment target, {
    required bool remove,
  }) async {
    if (!_enabled) return;
    if (remove) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Удалить комментарий?'),
          content: const Text('Восстановить его не получится.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Удалить'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true || !_enabled) return;
    }
    setState(() => _busyId = target.id);
    try {
      final result = remove
          ? await _repository.remove(widget.releaseId, target.id)
          : await _repository.setLike(
              widget.releaseId,
              target.id,
              liked: !target.isLiked,
            );
      if (!mounted) return;
      setState(() => thread.replace(result));
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_message(error))));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _compose({
    CommentThread? thread,
    ReleaseComment? reply,
    ReleaseComment? edit,
  }) {
    setState(() {
      _draft = (thread: thread, reply: reply, edit: edit);
      _writeError = null;
    });
  }

  void _startCooldown(int seconds) {
    _timer?.cancel();
    _cooldown = seconds;
    if (seconds <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final remaining = (seconds - timer.tick).clamp(0, seconds);
      if (_draft == null) {
        _cooldown = remaining;
      } else {
        setState(() => _cooldown = remaining);
      }
      if (_cooldown == 0) timer.cancel();
    });
  }

  Future<void> _submit(String text, {required bool spoiler}) async {
    final draft = _draft;
    if (draft == null ||
        _sending ||
        widget.viewerId == null ||
        widget.banned ||
        widget.newAccount) {
      return;
    }
    final edit = draft.edit;
    if (edit == null && (widget.closed || _cooldown > 0)) return;
    setState(() {
      _sending = true;
      _writeError = null;
    });
    try {
      final result = edit != null
          ? await _repository.update(
              widget.releaseId,
              edit.id,
              message: text,
              isSpoiler: spoiler,
            )
          : await _repository.create(
              widget.releaseId,
              message: text,
              parentId: draft.reply?.id,
              isSpoiler: spoiler,
            );
      if (!mounted) return;
      setState(() {
        _sending = false;
        _draft = null;
        if (edit != null) {
          draft.thread?.replace(result);
          _revealed.remove(result.id);
          return;
        }
        _startCooldown(15);
        if (_total case final total?) _total = total + 1;
        if (draft.thread case final thread?) {
          thread.addReply(result);
        } else {
          _threads.insert(0, CommentThread(result));
          if (_scroll.hasClients) _scroll.jumpTo(0);
        }
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _writeError = _message(error);
        if (error case CommentsException(retryAfter: final seconds?)) {
          _startCooldown(seconds);
        }
      });
    }
  }

  Widget _body(CommentThread thread, ReleaseComment comment) {
    final own = widget.viewerId != null && widget.viewerId == comment.authorId;
    final revealed = _revealed.contains(comment.id);
    return CommentBody(
      key: ValueKey(comment.id),
      comment: comment,
      busy: _busyId == comment.id,
      enabled: _enabled,
      revealed: revealed,
      onReveal: () => setState(() {
        if (revealed) {
          _revealed.remove(comment.id);
        } else {
          _revealed.add(comment.id);
        }
      }),
      onLike: own
          ? null
          : widget.guest
          ? _login
          : () => _change(thread, comment, remove: false),
      onReply: widget.closed
          ? null
          : widget.guest
          ? _login
          : () => _compose(thread: thread, reply: comment),
      onEdit: own && comment.isEditable
          ? () => _compose(thread: thread, edit: comment)
          : null,
      onRemove: own ? () => _change(thread, comment, remove: true) : null,
    );
  }

  Widget _thread(CommentThread thread) => Card(
    key: ValueKey(thread.root.id),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _body(thread, thread.root),
          if (thread.count > 0)
            TextButton.icon(
              onPressed: () => _toggleReplies(thread),
              icon: Icon(
                thread.expanded ? Icons.expand_less : Icons.expand_more,
              ),
              label: Text(
                thread.expanded
                    ? 'Свернуть ответы'
                    : 'Ответы · ${thread.count}',
              ),
            ),
          if (thread.expanded) ...[
            for (final reply in thread.replies)
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [const Divider(), _body(thread, reply)],
                ),
              ),
            _pager(
              loading: thread.loading,
              error: thread.error,
              more: thread.hasMore,
              label: 'Ещё ответы',
              onLoad: () => _loadReplies(thread),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _pager({
    required bool loading,
    required String? error,
    required bool more,
    required String label,
    required VoidCallback onLoad,
  }) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Column(
        children: [
          Text(error),
          TextButton(onPressed: onLoad, child: const Text('Повторить')),
        ],
      );
    }
    if (!more) return const SizedBox.shrink();
    return Center(
      child: OutlinedButton(onPressed: onLoad, child: Text(label)),
    );
  }

  Widget _footer() {
    if (widget.profileError) {
      return TextButton(
        onPressed: ProfileScope.profileSMOf(context, listen: false).read,
        child: const Text('Не удалось загрузить профиль. Повторить'),
      );
    }
    if (widget.banned) return const Text('Аккаунт заблокирован');
    if (widget.newAccount) {
      return const Text(
        'Новые аккаунты смогут комментировать и ставить лайки чуть позже.',
      );
    }
    if (_draft case final draft?) {
      final reply = draft.reply;
      final edit = draft.edit;
      return CommentEditor(
        title: edit != null
            ? 'Редактировать комментарий'
            : reply == null
            ? 'Новый комментарий'
            : 'Ответ для ${reply.nickname ?? 'пользователя'}',
        initialText:
            edit?.message ??
            (reply == null
                ? ''
                : draft.thread?.mentionFor(reply, widget.viewerId) ?? ''),
        spoiler: edit?.isSpoiler ?? false,
        editing: edit != null,
        cooldown: edit == null ? _cooldown : 0,
        sending: _sending,
        error: _writeError,
        onCancel: () => setState(() => _draft = null),
        onSubmit: _submit,
      );
    }
    if (widget.closed) return const Text('Обсуждение закрыто');
    if (widget.guest) {
      return TextButton.icon(
        onPressed: _login,
        icon: const Icon(Icons.login),
        label: const Text('Войти, чтобы комментировать'),
      );
    }
    return FilledButton.icon(
      onPressed: _enabled ? _compose : null,
      label: const Text('Написать комментарий'),
      icon: const Icon(Icons.add_comment_outlined),
    );
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 840),
      child: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _load(refresh: true),
                child: ListView.builder(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(8),
                  itemCount: _threads.length + 2,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      if (_total case final total? when total > 0) {
                        return Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text('Всего комментариев · $total'),
                        );
                      }
                      return const SizedBox.shrink();
                    }
                    final thread = _threads.elementAtOrNull(index - 1);
                    if (thread != null) return _thread(thread);
                    if (_threads.isEmpty && !_loading && _loadError == null) {
                      return const Center(child: Text('Комментариев пока нет'));
                    }
                    return _pager(
                      loading: _loading,
                      error: _loadError,
                      more: _nextCursor != null,
                      label: 'Ещё комментарии',
                      onLoad: () => _load(refresh: _refreshFailed),
                    );
                  },
                ),
              ),
            ),
            const Divider(height: 1),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight * 0.8,
              ),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: _footer(),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
