import 'package:aniliberty_multiplatform/src/common/widget/previous_pages.dart';
import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/domain/entity/catalog_filter_entity.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/domain/entity/catalog_link.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/domain/state/catalog_references_state.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/widget/catalog_release/catalog_release_list_item.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/widget/catalog_release/catalog_search_field.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/widget/consumer/catalog_references_state_consumer.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/widget/consumer/catalog_release_state_consumer.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/widget/scope/catalog_scope.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/widget/widget_model/catalog_release_wm.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/library_actions.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:material_ui/material_ui.dart';

class CatalogReleaseScreen extends StatefulWidget {
  final Map<String, String> arguments;

  const CatalogReleaseScreen({this.arguments = const {}, super.key});

  @override
  State<CatalogReleaseScreen> createState() => _CatalogReleaseScreenState();
}

class _CatalogReleaseScreenState extends State<CatalogReleaseScreen> {
  late CatalogLink _link;

  @override
  void initState() {
    super.initState();
    _readLink();
  }

  @override
  void didUpdateWidget(CatalogReleaseScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!mapEquals(oldWidget.arguments, widget.arguments)) _readLink();
  }

  void _readLink() {
    _link = CatalogLink.parse(widget.arguments);
    if (_link.requiresReferences) {
      final references = CatalogScope.catalogReferencesSMOf(
        context,
        listen: false,
      );
      if (!references.state.isSuccess) {
        CatalogScope.catalogReleaseWMOf(
          context,
          listen: false,
        ).cancelPendingSearch();
        _readReferences();
      }
    }
  }

  void _readReferences() => CatalogScope.catalogFilterWMOf(
    context,
    listen: false,
  ).readReferences();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Каталог релизов')),
    body: LibraryActionsScope(
      child: CatalogReferencesStateBuilder(
        builder: (context, state, _) {
          final references = state.maybeMap<AnimeCatalogReferencesModel?>(
            orElse: () => null,
            success: (value) => value.references,
          );
          if (_link.requiresReferences && references == null) {
            return state.isError
                ? ErrorLayout(onTap: _readReferences)
                : const ProgressLayout();
          }
          return _BodyLayout(
            filter: _link.toFilter(references),
            page: _link.page,
          );
        },
      ),
    ),
  );
}

class _BodyLayout extends StatefulWidget {
  final CatalogFilterEntity filter;
  final int page;

  const _BodyLayout({required this.filter, required this.page});

  @override
  State<_BodyLayout> createState() => _BodyLayoutState();
}

class _BodyLayoutState extends State<_BodyLayout> {
  late final ICatalogReleaseWM _catalogReleaseWM;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _catalogReleaseWM = CatalogScope.catalogReleaseWMOf(context, listen: false);
    _scrollController = ScrollController()..addListener(_onScroll);

    _catalogReleaseWM.openPage(widget.filter, widget.page);
  }

  @override
  void didUpdateWidget(_BodyLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.page == oldWidget.page && widget.filter == oldWidget.filter) {
      return;
    }
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    _catalogReleaseWM.openPage(widget.filter, widget.page);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CatalogReleaseStateBuilder(
    builder: (context, state, _) {
      return CustomScrollView(
        scrollCacheExtent: const ScrollCacheExtent.pixels(
          CatalogReleaseListItem.height * 10,
        ),
        controller: _scrollController,
        slivers: [
          const SliverToBoxAdapter(child: CatalogSearchField()),
          if (state.firstPage > 1)
            SliverToBoxAdapter(
              child: PreviousPages(
                firstPage: state.firstPage,
                onFirst: _catalogReleaseWM.onFirst,
                onPrevious: state.hasPrevious
                    ? _catalogReleaseWM.onPrevious
                    : null,
                busy: state.isProgress,
                loading: state.isLoadingPrevious,
                failed: state.previousFailed,
              ),
            ),
          if (state.isFatal)
            const _FatalErrorLayout()
          else if (state.release.isNotEmpty)
            _DataLayout(state.release)
          else if (state.isSuccess || state.previousFailed)
            const _EmptyLayout()
          else
            const _ProgressLayout(),
          if (state.release.isNotEmpty &&
              !state.pagination.isEndOfPage &&
              !state.isLoadingPrevious &&
              !state.previousFailed)
            SliverToBoxAdapter(
              child: Center(
                child: state.isProgress
                    ? const ProgressLayout()
                    : TextButton(
                        onPressed: _catalogReleaseWM.onReadReleases,
                        child: Text(
                          state.isError ? 'Повторить загрузку' : 'Показать ещё',
                        ),
                      ),
              ),
            ),
        ],
      );
    },
  );

  void _onScroll() {
    if (!_isBottom) return;
    _catalogReleaseWM.onScrollList();
  }

  bool get _isBottom {
    if (!_scrollController.hasClients) return false;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.offset;
    return currentScroll >= (maxScroll * 0.9);
  }
}

class _FatalErrorLayout extends StatelessWidget {
  const _FatalErrorLayout();

  @override
  Widget build(BuildContext context) => SliverFillRemaining(
    child: ErrorLayout(onTap: () => _onTap(context)),
    hasScrollBody: false,
  );

  void _onTap(BuildContext context) => CatalogScope.catalogReleaseWMOf(
    context,
    listen: false,
  ).onReadReleases();
}

class _ProgressLayout extends StatelessWidget {
  const _ProgressLayout();

  @override
  Widget build(BuildContext context) => const SliverFillRemaining(
    child: ProgressLayout(),
    hasScrollBody: false,
  );
}

class _DataLayout extends StatelessWidget {
  final List<AnimeReleaseModel> releases;

  const _DataLayout(this.releases);

  @override
  Widget build(BuildContext context) => SliverList.separated(
    itemCount: releases.length,
    itemBuilder: (context, index) {
      final animeRelease = releases.elementAtOrNull(index);
      if (animeRelease == null) return null;
      return CatalogReleaseListItem(
        animeRelease: animeRelease,
        key: ValueKey(animeRelease.alias),
      );
    },
    separatorBuilder: (context, index) => const SizedBox(height: 16),
  );
}

class _EmptyLayout extends StatelessWidget {
  const _EmptyLayout();

  @override
  Widget build(BuildContext context) => SliverFillRemaining(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const PlaceholderImage(height: 150, width: 150),
        Text(
          'Ни одного релиза',
          style: Theme.of(context).textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        Text(
          'По вашим параметрам не найдено ни одного релиза',
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    ),
    hasScrollBody: false,
  );
}
