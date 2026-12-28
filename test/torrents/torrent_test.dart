import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/domain/torrent.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/domain/torrent_links.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/domain/torrent_list_sm.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/domain/torrent_repository.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/widget/torrent_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/release_fixture.dart';

void main() {
  const links = TorrentLinks('https://example.invalid/api/v1');
  test('RSS and file links preserve the API prefix and the correct ID', () {
    expect(links.file(99).path, '/api/v1/anime/torrents/99/file');
    expect(links.rss().path, '/api/v1/anime/torrents/rss');
    expect(
      links.rss(releaseId: 7).path,
      '/api/v1/anime/torrents/rss/release/7',
    );
  });

  test('magnet field never opens another protocol or a host', () {
    expect(TorrentLinks.magnet('https://example.invalid'), isNull);
    expect(
      TorrentLinks.magnet('magnet://example.invalid?xt=urn:btih:abc'),
      isNull,
    );
    expect(TorrentLinks.magnet('magnet:?xt=urn:btih:abc')?.scheme, 'magnet');
  });

  test('a legacy color object can omit its display name', () {
    expect(
      TorrentAttribute.fromJson({'description': null}).description,
      isNull,
    );
  });

  test('listing a release uses a single unpaginated request', () async {
    final repository = _Repository();
    final manager = TorrentListSM(repository: repository, releaseId: 7);
    addTearDown(manager.close);
    await manager.load();
    await manager.load();
    expect(repository.releaseIds, [7]);
    expect(repository.pages, isEmpty);
    expect(manager.state.nextPage, isNull);
  });

  test('a failed archive page retries once and deduplicates entries', () async {
    final repository = _Repository();
    final manager = TorrentListSM(repository: repository, limit: 2);
    addTearDown(manager.close);
    await Future.wait([manager.load(), manager.load()]);
    await manager.load();
    expect(manager.state.status, TorrentStatus.error);
    expect(manager.state.items.map((item) => item.id), [1, 2]);
    await manager.load();
    await manager.load();
    expect(repository.pages, [1, 2, 2]);
    expect(manager.state.items.map((item) => item.id), [1, 2, 3]);
    expect(manager.state.nextPage, isNull);
  });

  for (final width in [320.0, 1152.0]) {
    testWidgets('details and actions fit at $width logical pixels', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                TorrentCard(
                  torrent: _torrent(1),
                  links: links,
                  showRelease: true,
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Magnet'), findsOneWidget);
      await tester.tap(find.text('Подробности раздачи'));
      await tester.pumpAndSettle();
      expect(find.text('Скачали: 20'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('restricted distributions have no link actions', (tester) async {
    final torrent = _torrent(1).copyWith(
      release: discoveryRelease(1).copyWith(isBlockedByCopyrights: true),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TorrentCard(torrent: torrent, links: links, showRelease: false),
        ),
      ),
    );
    expect(find.text('Раздача недоступна'), findsOneWidget);
    expect(find.text('Скачать'), findsNothing);
    expect(find.text('Magnet'), findsNothing);
  });
}

Torrent _torrent(int id) => Torrent(
  id: id,
  size: 2 * 1024 * 1024 * 1024,
  label: 'Season $id',
  seeders: 5,
  leechers: 7,
  completedTimes: 20,
  release: discoveryRelease(7),
  magnet: 'magnet:?xt=urn:btih:abc',
  updatedAt: DateTime.utc(2026),
  members: const [],
  quality: const TorrentAttribute(description: '1080p'),
);

class _Repository implements ITorrentRepository {
  final pages = <int>[];
  final releaseIds = <int>[];

  @override
  Future<TorrentList> forRelease(int releaseId) async {
    releaseIds.add(releaseId);
    return TorrentList(data: [_torrent(1)]);
  }

  @override
  Future<TorrentList> latest({required int page, required int limit}) async {
    pages.add(page);
    if (pages.length == 2) throw Exception('offline');
    return TorrentList(
      data: [_torrent(page), _torrent(page + 1)],
      meta: AnimeCommonMetaModel(
        pagination: AnimeCommonPaginationModel(
          total: 4,
          count: 2,
          perPage: limit,
          currentPage: page,
          totalPages: 2,
        ),
      ),
    );
  }
}
