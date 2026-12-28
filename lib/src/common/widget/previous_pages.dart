import 'package:material_ui/material_ui.dart';

/// Navigation above a list opened from a paginated website link.
///
/// Keep the first-page action available even if the linked page fails to load.
/// Pass [onPrevious] only when records can be prepended to the visible list.
class PreviousPages extends StatelessWidget {
  final int firstPage;
  final VoidCallback onFirst;
  final VoidCallback? onPrevious;
  final bool loading;
  final bool failed;
  final bool busy;

  const PreviousPages({
    required this.firstPage,
    required this.onFirst,
    this.onPrevious,
    this.loading = false,
    this.failed = false,
    this.busy = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (firstPage <= 1) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: [
          Text(
            'Страница $firstPage',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          TextButton.icon(
            onPressed: onFirst,
            icon: const Icon(Icons.first_page),
            label: const Text('На первую страницу'),
          ),
          if (loading)
            const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else if (onPrevious != null)
            OutlinedButton.icon(
              onPressed: busy ? null : onPrevious,
              icon: Icon(failed ? Icons.refresh : Icons.expand_less),
              label: Text(
                failed
                    ? 'Повторить загрузку предыдущих'
                    : 'Показать предыдущие',
              ),
            ),
        ],
      ),
    );
  }
}
