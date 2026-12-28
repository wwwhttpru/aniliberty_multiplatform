import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/library_membership.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/notification_preferences.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps the scrollable subtree mounted across authentication changes.
class LibraryActionsScope extends StatelessWidget {
  final Widget child;
  final ILibraryRepository? _library;
  final LibrarySection? _section;

  const LibraryActionsScope({required this.child, super.key})
    : _library = null,
      _section = null;

  /// A personal list already knows its own membership. Only fetch the other one.
  const LibraryActionsScope.forList({
    required ILibraryRepository this._library,
    required LibrarySection this._section,
    required this.child,
    super.key,
  });

  /// The detail view also uses this repository for ratings and notifications.
  const LibraryActionsScope.forRelease({
    required ILibraryRepository this._library,
    required this.child,
    super.key,
  }) : _section = null;

  @override
  Widget build(BuildContext context) {
    final library = _library;
    if (library != null) {
      return _Session(
        auth: const AuthState.authenticated(),
        library: library,
        section: _section,
        child: child,
      );
    }
    return AuthStateBuilder(
      builder: (context, state, _) => _Session(auth: state, child: child),
    );
  }
}

class _Session extends StatefulWidget {
  final AuthState auth;
  final ILibraryRepository? library;
  final Widget child;
  final LibrarySection? section;
  const _Session({
    required this.auth,
    required this.child,
    this.library,
    this.section,
  });

  @override
  State<_Session> createState() => _SessionState();
}

class _SessionState extends State<_Session> {
  _Memberships? _data;
  bool _covered = false;
  bool _needsRefresh = true;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  @override
  void didUpdateWidget(_Session oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.auth == oldWidget.auth &&
        widget.library == oldWidget.library &&
        widget.section == oldWidget.section) {
      return;
    }
    _data?.dispose();
    _bind();
    _needsRefresh = true;
    _refreshIfVisible();
  }

  void _bind() {
    _data = null;
    if (!widget.auth.isAuthenticated) return;
    final library =
        widget.library ??
        AuthScope.containerOf(context, listen: false).createLibrary();
    _data = _Memberships(library);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The catalog's own navigator remains current while a root release
    // covers it. Both opaque routes and inactive tabs disable tickers.
    final covered =
        !TickerMode.valuesOf(context).enabled ||
        (widget.library == null && ModalRoute.isCurrentOf(context) == false);
    // A card can change on the detail page. Our own collection dialog
    // writes to this same cache and does not require another round trip.
    if (!_covered && covered && !(_data?.choosing ?? false)) {
      _needsRefresh = true;
    }
    _covered = covered;
    _refreshIfVisible();
  }

  void _refreshIfVisible() {
    if (!_needsRefresh || _covered) return;
    _needsRefresh = false;
    _data?.refresh(widget.section);
  }

  @override
  void dispose() {
    _data?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Access(
    memberships: _data,
    section: widget.section,
    guest: widget.auth.isUnauthenticated,
    child: widget.child,
  );
}

class _Access extends InheritedWidget {
  final _Memberships? memberships;
  final LibrarySection? section;
  final bool guest;
  const _Access({
    required this.memberships,
    required this.section,
    required this.guest,
    required super.child,
  });

  @override
  bool updateShouldNotify(_Access oldWidget) =>
      memberships != oldWidget.memberships || guest != oldWidget.guest;
}

final class _Memberships {
  final LibraryMembership<bool> favorites;
  final LibraryMembership<CollectionStatus> collections;
  bool choosing = false;

  _Memberships(ILibraryRepository library)
    : favorites = LibraryMembership(
        read: () async => {
          for (final id in await library.favorites()) id: true,
        },
        write: (id, value) => library.setFavorite(id, enabled: value ?? false),
      ),
      collections = LibraryMembership(
        read: library.collections,
        write: library.setCollection,
      );

  void refresh(LibrarySection? section) {
    if (section != LibrarySection.favorites) unawaited(favorites.refresh());
    if (section != LibrarySection.collections) unawaited(collections.refresh());
  }

  void dispose() {
    favorites.dispose();
    collections.dispose();
  }
}

/// Shared actions for catalog cards and the full release screen.
class LibraryActions extends StatelessWidget {
  final int releaseId;
  final bool compact;
  final List<Widget> additionalActions;
  const LibraryActions({
    required this.releaseId,
    this.compact = false,
    this.additionalActions = const [],
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final access = context.dependOnInheritedWidgetOfExactType<_Access>();
    if (access == null) return const SizedBox.shrink();
    final data = access.memberships;
    return Wrap(
      key: ObjectKey(data),
      spacing: compact ? 0 : 8,
      children: [
        if (access.section != LibrarySection.favorites)
          _MembershipButton<bool>(
            releaseId: releaseId,
            membership: data?.favorites,
            guest: access.guest,
            compact: compact,
            name: 'Избранное',
            tooltip: (value) => (value ?? false)
                ? 'Убрать из избранного'
                : 'Добавить в избранное',
            icon: (value) =>
                (value ?? false) ? Icons.favorite : Icons.favorite_border,
            text: (value) => (value ?? false) ? 'В избранном' : 'В избранное',
            change: (_, value) async => (value: (value ?? false) ? null : true),
          ),
        if (access.section != LibrarySection.collections)
          _MembershipButton<CollectionStatus>(
            releaseId: releaseId,
            membership: data?.collections,
            guest: access.guest,
            compact: compact,
            name: 'Коллекция',
            tooltip: (value) => value == null
                ? 'Добавить в коллекцию'
                : 'Коллекция: ${value.label}',
            icon: (value) =>
                value == null ? Icons.bookmark_border : Icons.bookmark,
            text: (value) => value?.label ?? 'В коллекцию',
            change: (context, value) => _chooseCollection(context, value, data),
          ),
        ...additionalActions,
      ],
    );
  }

  Future<({CollectionStatus? value})?> _chooseCollection(
    BuildContext context,
    CollectionStatus? current,
    _Memberships? data,
  ) async {
    if (data == null || data.choosing) return null;
    data.choosing = true;
    try {
      return await chooseLibraryValue(
        context,
        title: 'Коллекция',
        current: current,
        choices: {for (final item in CollectionStatus.values) item: item.label},
        removeLabel: 'Убрать из коллекции',
      );
    } finally {
      data.choosing = false;
    }
  }
}

class _MembershipButton<T extends Object> extends StatelessWidget {
  final int releaseId;
  final LibraryMembership<T>? membership;
  final bool guest;
  final bool compact;
  final String name;
  final String Function(T?) tooltip;
  final IconData Function(T?) icon;
  final String Function(T?) text;
  final Future<({T? value})?> Function(BuildContext, T?) change;

  const _MembershipButton({
    required this.releaseId,
    required this.membership,
    required this.guest,
    required this.compact,
    required this.name,
    required this.tooltip,
    required this.icon,
    required this.text,
    required this.change,
  });

  @override
  Widget build(BuildContext context) {
    final source = membership;
    if (source == null) return _button(context);
    return ListenableBuilder(
      listenable: source,
      builder: (context, _) => _button(context),
    );
  }

  Widget _button(BuildContext context) {
    final source = membership;
    final busy = source?.isBusy(releaseId) ?? !guest;
    final retry = source?.needsRetry ?? false;
    final value = source?.value(releaseId);
    final hint = retry ? 'Повторить загрузку: $name' : tooltip(value);
    final symbol = busy
        ? const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(retry ? Icons.refresh : icon(value));
    final onPressed = busy ? null : () => _activate(context);
    if (compact) {
      return IconButton(tooltip: hint, onPressed: onPressed, icon: symbol);
    }
    return Tooltip(
      message: hint,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: symbol,
        label: Text(retry || busy ? name : text(value)),
      ),
    );
  }

  Future<void> _activate(BuildContext context) async {
    if (guest) {
      AuthScope.containerOf(
        context,
        listen: false,
      ).navigationInteractor.openLogin();
      return;
    }
    final source = membership;
    if (source == null || source.isBusy(releaseId)) return;
    if (source.needsRetry) return source.refresh();
    final current = source.value(releaseId);
    final next = await change(context, current);
    if (!context.mounted || next == null || next.value == current) return;
    try {
      await source.set(releaseId, next.value);
    } on Exception catch (error) {
      if (context.mounted) showLibraryError(context, error);
    }
  }
}

/// Distinguishes dismissing the dialog from clearing the current choice.
Future<({T? value})?> chooseLibraryValue<T extends Object>(
  BuildContext context, {
  required String title,
  required T? current,
  required Map<T, String> choices,
  required String removeLabel,
}) => showDialog<({T? value})>(
  context: context,
  builder: (context) => SimpleDialog(
    title: Text(title),
    children: [
      for (final item in choices.entries)
        ListTile(
          title: Text(item.value),
          selected: current == item.key,
          onTap: () => Navigator.pop(context, (value: item.key)),
        ),
      if (current != null)
        ListTile(
          title: Text(removeLabel),
          onTap: () => Navigator.pop(context, (value: null)),
        ),
    ],
  ),
);
