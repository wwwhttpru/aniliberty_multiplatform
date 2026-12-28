final _pageNumber = RegExp(r'^[1-9][0-9]{0,6}$');

/// Reads a positive decimal page from a site URL or a restored route.
/// Ignore malformed values and avoid integer overflow in server-side offsets.
int sitePage(Map<String, String> arguments) {
  final raw = arguments['page'];
  if (raw == null || !_pageNumber.hasMatch(raw)) {
    return 1;
  }
  return int.tryParse(raw) ?? 1;
}
