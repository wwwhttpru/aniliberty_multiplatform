import 'dart:async';

import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/history/widget/episode_progress_actions.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/library_actions.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/notification_preferences.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/scope/releases_scope.dart';
import 'package:material_ui/material_ui.dart';

/// Account actions stay independent of the public release request.
class ReleaseAccountActions extends StatelessWidget {
  final AnimeReleaseModel release;
  const ReleaseAccountActions({required this.release, super.key});

  @override
  Widget build(BuildContext context) => AuthStateBuilder(
    builder: (context, state, _) => Column(
      key: ValueKey((release.id, state.isAuthenticated)),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (state.isAuthenticated)
          _LibraryActions(id: release.id)
        else if (state.isUnauthenticated)
          TextButton.icon(
            onPressed: () => _login(context),
            icon: const Icon(Icons.login),
            label: const Text('Войти для оценки и добавления в коллекцию'),
          ),
        if (release.episodes?.isNotEmpty ?? false)
          EpisodeProgressActions(release: release),
        TextButton.icon(
          onPressed: () => _comments(context),
          icon: const Icon(Icons.forum_outlined),
          label: Text(switch ((
            release.isCommentsClosed,
            release.commentsCount,
          )) {
            (true, _) => 'Комментарии · обсуждение закрыто',
            (_, final count?) => 'Комментарии ($count)',
            _ => 'Комментарии',
          }),
        ),
      ],
    ),
  );

  void _comments(BuildContext context) => ReleasesScope.navigationInteractorOf(
    context,
    listen: false,
  ).openComments(release.alias);

  void _login(BuildContext context) => AuthScope.containerOf(
    context,
    listen: false,
  ).navigationInteractor.openLogin();
}

class _LibraryActions extends StatefulWidget {
  final int id;
  const _LibraryActions({required this.id});

  @override
  State<_LibraryActions> createState() => _LibraryActionsState();
}

class _LibraryActionsState extends State<_LibraryActions> {
  late final ILibraryRepository _library;
  @override
  void initState() {
    super.initState();
    _library = AuthScope.containerOf(context, listen: false).createLibrary();
  }

  @override
  Widget build(BuildContext context) => LibraryActionsScope.forRelease(
    library: _library,
    child: LibraryActions(
      releaseId: widget.id,
      additionalActions: [
        _Action<int?>(
          label: 'Оценка',
          load: _score,
          change: _chooseScore,
          icon: (value) => value == null ? Icons.star_outline : Icons.star,
          text: (value) => value == null ? 'Оценить' : 'Моя оценка: $value',
        ),
        _Action<bool>(
          label: 'Уведомления',
          load: _subscription,
          change: _toggleSubscription,
          icon: (value) =>
              value ? Icons.notifications_active : Icons.notifications_none,
          text: (value) => value ? 'Подписка оформлена' : 'Подписаться',
        ),
      ],
    ),
  );

  Future<bool> _subscription() async =>
      (await _library.subscriptions()).contains(widget.id);
  Future<int?> _score() => _library.score(widget.id);

  Future<bool> _toggleSubscription(bool value) async {
    await _library.setSubscription(widget.id, enabled: !value);
    return !value;
  }

  Future<int?> _chooseScore(int? current) async {
    final choice = await chooseLibraryValue<int>(
      context,
      title: 'Моя оценка',
      current: current,
      choices: {for (var i = 10; i >= 1; i--) i: '$i из 10'},
      removeLabel: 'Снять оценку',
    );
    if (!mounted || choice == null || choice.value == current) return current;
    await _library.setScore(widget.id, choice.value);
    return choice.value;
  }
}

/// A failing optional endpoint must not disable unrelated actions.
class _Action<T> extends StatefulWidget {
  final String label;
  final Future<T> Function() load;
  final Future<T> Function(T) change;
  final IconData Function(T) icon;
  final String Function(T) text;
  const _Action({
    required this.label,
    required this.load,
    required this.change,
    required this.icon,
    required this.text,
  });
  @override
  State<_Action<T>> createState() => _ActionState<T>();
}

class _ActionState<T> extends State<_Action<T>> {
  ({T value})? _loaded;
  bool _busy = false;
  bool _covered = true;
  bool _refreshPending = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final covered = !TickerMode.valuesOf(context).enabled;
    final revealed = _covered && !covered;
    _covered = covered;
    if (revealed) {
      _refreshPending = true;
      unawaited(_run());
    }
  }

  Future<void> _run() async {
    if (_busy || _covered) return;
    final old = _refreshPending ? null : _loaded;
    _refreshPending = false;
    setState(() {
      _busy = true;
      _loaded = old;
    });
    try {
      final result = old == null
          ? await widget.load()
          : await widget.change(old.value);
      if (mounted) _loaded = (value: result);
    } on Exception catch (error) {
      if (!mounted || old == null) return;
      showLibraryError(context, error);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (_refreshPending) unawaited(_run());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _loaded;
    return OutlinedButton.icon(
      onPressed: _busy ? null : _run,
      icon: _busy
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(data == null ? Icons.refresh : widget.icon(data.value)),
      label: Text(data == null ? widget.label : widget.text(data.value)),
    );
  }
}
