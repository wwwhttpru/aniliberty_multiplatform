import 'package:aniliberty_multiplatform/src/common/widget/open_external_link.dart';
import 'package:aniliberty_multiplatform/src/features/profile/domain/account_repository.dart';
import 'package:material_ui/material_ui.dart';

/// Keep the native form available if an action requires a first-party origin.
class AccountFeedback extends StatelessWidget {
  final AccountException failure;
  final String section;

  const AccountFeedback({
    required this.failure,
    required this.section,
    super.key,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          failure.message,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        if (failure.restricted)
          TextButton.icon(
            onPressed: () => openExternalLink(
              context,
              Uri.https('www.aniliberty.top', '/settings/$section'),
              useBrowserView: true,
            ),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Открыть настройки на сайте'),
          ),
      ],
    ),
  );
}
