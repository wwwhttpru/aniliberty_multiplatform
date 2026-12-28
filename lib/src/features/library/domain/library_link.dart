import 'package:aniliberty_multiplatform/src/common/site_page.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';

/// Personal lists have distinct search and selection parameters.
final class LibraryLink {
  static final _codes = RegExp(r'^[a-zA-Z0-9_]+(,[a-zA-Z0-9_]+)*$');
  final Map<String, String> arguments;

  const LibraryLink._(this.arguments);

  factory LibraryLink.parse(LibrarySection section, Map<String, String> query) {
    final search = query['search']?.trim();
    final selected = query['collection']?.toLowerCase();
    final status = CollectionStatus.values
        .where((item) => item.name == selected)
        .firstOrNull;
    final page = sitePage(query);
    return LibraryLink._({
      if (page > 1) 'page': '$page',
      if (section != LibrarySection.notifications &&
          search != null &&
          search.isNotEmpty)
        'search': search,
      if (section == LibrarySection.collections && status != null)
        'collection': status.name,
      if (section == LibrarySection.favorites)
        for (final filter in LibraryFilter.values)
          if (query[filter.name] case final value?
              when value.length <= 2048 && _codes.hasMatch(value))
            filter.name: value,
    });
  }

  String get search => arguments['search'] ?? '';
  int get page => sitePage(arguments);
  CollectionStatus get status =>
      CollectionStatus.values
          .where(
            (item) => item.name == arguments['collection'],
          )
          .firstOrNull ??
      CollectionStatus.planned;
  LibraryFilters get filters => {
    for (final filter in LibraryFilter.values)
      if (arguments[filter.name] case final value?)
        filter: value.split(',').toSet(),
  };
}
