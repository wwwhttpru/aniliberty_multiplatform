import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/app/app.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:aniliberty_multiplatform/src/features/settings/settings.dart';
import 'package:aniliberty_multiplatform/src/features/tab_bar/tab_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_state_flutter/yx_state_flutter.dart';

/// Search already has a dedicated button in the tab scaffold.
class HomeShortcuts extends StatefulWidget {
  const HomeShortcuts({super.key});

  @override
  State<HomeShortcuts> createState() => _HomeShortcutsState();
}

class _HomeShortcutsState extends State<HomeShortcuts> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) =>
      StateBuilder<SettingValueState<Set<QuickAction>>>(
        stateReadable: SettingsScope.containerOf(context).quickActionsSM,
        builder: (context, state, _) => ShortcutButtons(
          enabled: state.value,
          loading: _loading,
          onSelected: _open,
        ),
      );

  void _open(QuickAction action) {
    final more = AppScope.containerOf(
      context,
      listen: false,
    ).moreContainerHolder.scope?.moreWM;
    switch (action) {
      case QuickAction.random:
        unawaited(_random());
      case QuickAction.settings:
        TabBarScope.containerOf(
          context,
          listen: false,
        ).navigationInteractor.goToMore();
        SettingsScope.containerOf(
          context,
          listen: false,
        ).navigationInteractor.openGeneralSettings();
      case QuickAction.favorites:
        more?.openLibrary(LibrarySection.favorites);
      case QuickAction.collections:
        more?.openLibrary(LibrarySection.collections);
      case QuickAction.history:
        more?.openHistory();
      case QuickAction.search:
        return;
    }
  }

  Future<void> _random() async {
    if (!mounted || _loading) {
      return;
    }
    setState(() => _loading = true);
    final releases = ReleasesScope.containerOf(context, listen: false);
    try {
      final result = await releases.releaseRepository.random(limit: 1);
      final alias = result.releases.firstOrNull?.alias;
      if (alias == null || alias.isEmpty) {
        throw const FormatException('Missing random release');
      }
      if (mounted && (ModalRoute.isCurrentOf(context) ?? true)) {
        releases.navigationInteractor.openRelease(alias);
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Не удалось выбрать релиз'),
            action: SnackBarAction(label: 'Повторить', onPressed: _random),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }
}

class ShortcutButtons extends StatelessWidget {
  final Set<QuickAction> enabled;
  final bool loading;
  final ValueChanged<QuickAction> onSelected;

  const ShortcutButtons({
    required this.enabled,
    required this.loading,
    required this.onSelected,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final actions = QuickAction.values
        .where((item) => item != QuickAction.search && enabled.contains(item))
        .toList();
    final width = MediaQuery.sizeOf(context).width;
    final limit = width < 360
        ? 2
        : width < 520
        ? 3
        : 5;
    final visible = actions.length > limit ? limit - 1 : actions.length;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final item in actions.take(visible))
          IconButton(
            tooltip: item.label,
            onPressed: loading && item == QuickAction.random
                ? null
                : () => onSelected(item),
            icon: loading && item == QuickAction.random
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(_icon(item)),
          ),
        if (actions.length > visible)
          PopupMenuButton<QuickAction>(
            tooltip: 'Быстрые действия',
            onSelected: onSelected,
            itemBuilder: (_) => [
              for (final item in actions.skip(visible))
                PopupMenuItem(value: item, child: Text(item.label)),
            ],
          ),
      ],
    );
  }

  IconData _icon(QuickAction action) => switch (action) {
    QuickAction.random => Icons.shuffle,
    QuickAction.settings => Icons.settings_outlined,
    QuickAction.favorites => Icons.favorite_border,
    QuickAction.collections => Icons.bookmarks_outlined,
    QuickAction.history => Icons.history,
    QuickAction.search => Icons.search,
  };
}
