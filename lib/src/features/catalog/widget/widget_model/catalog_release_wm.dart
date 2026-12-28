import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/catalog/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/domain/entity/catalog_link.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:meta/meta.dart';

abstract interface class ICatalogReleaseWM {
  void cancelPendingSearch();
  void openPage(CatalogFilterEntity filter, int page);
  void onPrevious();
  void onFirst();

  /// Возвращает текст поиска
  String get search;

  /// Вызывается при начальной загрузки данных
  void onReadReleases();

  /// Вызывается при скроле списка для подзагрузки данных
  void onScrollList();

  /// Вызывается при нажатии на кнопку фильтра
  void onTapOpenFilter();

  /// Вызывается при вводе текста
  void onSearch(String value);

  /// Открывает страницу релиза
  void openRelease(String alias);
}

final class CatalogReleaseWM implements ICatalogReleaseWM {
  final ICatalogNavigationInteractor _catalogNavigationInteractor;
  final IReleasesNavigationInteractor _releasesNavigationInteractor;
  final CatalogReleaseSM _catalogReleaseSM;
  final CatalogFilterSM _catalogFilterSM;

  /// Текущий фильтр
  CatalogFilterEntity _filter;

  int? _requestedPage;
  Timer? _debounce;
  String? _pendingQuery;

  /// Подписка на изменение фильтра
  StreamSubscription<CatalogFilterState>? _catalogFilterSub;

  @override
  String get search => _pendingQuery ?? _filter.search ?? '';

  CatalogReleaseWM({
    required this._catalogNavigationInteractor,
    required this._releasesNavigationInteractor,
    required this._catalogReleaseSM,
    required CatalogFilterSM catalogFilterSM,
  }) : _catalogFilterSM = catalogFilterSM,
       _filter = catalogFilterSM.state.filter;

  /// Initializes the interactor.
  @mustCallSuper
  Future<void> init() {
    assert(
      _catalogFilterSub == null,
      'Catalog filter subscription must be null',
    );

    _catalogFilterSub ??= _catalogFilterSM.stream.listen(_onCatalogFilter);
    return Future<void>.value();
  }

  /// Closes the interactor.
  @mustCallSuper
  Future<void> dispose() async {
    assert(
      _catalogFilterSub != null,
      'Catalog filter subscription must not be null',
    );

    cancelPendingSearch();
    await _catalogFilterSub?.cancel();
    _catalogFilterSub = null;
  }

  @override
  void cancelPendingSearch() {
    _debounce?.cancel();
    _debounce = null;
    _pendingQuery = null;
  }

  @override
  void openPage(CatalogFilterEntity filter, int page) {
    if (_filter == filter && _requestedPage == page) return;
    cancelPendingSearch();
    _requestedPage = page;
    _filter = filter;
    unawaited(_catalogFilterSM.restore(filter));
    unawaited(_catalogReleaseSM.onRefresh(filter, firstPage: page));
  }

  @override
  void onPrevious() => unawaited(_catalogReleaseSM.onPrevious(_filter));

  @override
  void onFirst() => _applyFilter(_filter);

  @override
  void onReadReleases() {
    final state = _catalogReleaseSM.state;
    if (state.isProgress) {
      return;
    }

    unawaited(_catalogReleaseSM.onPagination(_filter));
  }

  @override
  void onScrollList() {
    if (!_catalogReleaseSM.state.isSuccess) {
      return;
    }

    unawaited(_catalogReleaseSM.onPagination(_filter));
  }

  @override
  void onTapOpenFilter() {
    _applyPendingQuery();
    unawaited(_catalogFilterSM.beginEdit());
    _catalogNavigationInteractor.openFilter();
  }

  @override
  void onSearch(String value) {
    final query = value.trim();
    if (query == search) return;
    _debounce?.cancel();
    _pendingQuery = query;
    _debounce = Timer(const Duration(milliseconds: 300), _applyPendingQuery);
  }

  void _applyPendingQuery() {
    _debounce?.cancel();
    final query = _pendingQuery;
    if (query == null) return;
    _pendingQuery = null;
    if (query == search) return;
    unawaited(_catalogFilterSM.searchUpdate(query));
  }

  void _onCatalogFilter(CatalogFilterState state) {
    if (!state.isSubmitted || _filter == state.filter) {
      return;
    }

    _applyFilter(state.filter);
  }

  void _applyFilter(CatalogFilterEntity filter) {
    _filter = filter;
    _requestedPage = 1;
    _catalogNavigationInteractor.updateArguments(
      CatalogLink.fromFilter(filter).arguments,
    );
    unawaited(_catalogReleaseSM.onRefresh(filter));
  }

  @override
  void openRelease(String alias) =>
      _releasesNavigationInteractor.openRelease(alias);
}
