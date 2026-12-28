import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/history/domain/playback_history.dart';
import 'package:aniliberty_multiplatform/src/features/history/widget/episode_progress_actions.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/release/release_episodes_layout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/discovery_host.dart';
import '../catalog/release_fixture.dart';
import 'account_fixture.dart';

class _Auth extends Fake implements AuthContainerOutputScope {
  @override
  final authSM = _Guest();
  @override
  final HistoryFactory historyFactory;
  _Auth(this.historyFactory);
}

class _Guest extends Fake implements AuthSM {
  @override
  AuthState get state => const AuthState.unauthenticated();
  @override
  Stream<AuthState> get stream => const Stream.empty();
}

final _release = discoveryRelease(7).copyWith(
  episodesTotal: 2,
  episodes: [
    for (final order in [1, 2])
      AnimeReleaseEpisodeModel(
        id: 'episode-$order',
        ordinal: order.toDouble(),
        opening: const AnimeReleaseEpisodeSkips(),
        ending: const AnimeReleaseEpisodeSkips(),
        preview: const PosterPreviewModel(
          optimized: PosterPreviewOptimizedModel(),
        ),
        duration: 1440,
        updatedAt: DateTime.utc(2026),
        sortOrder: order,
      ),
  ],
);

void main() {
  testWidgets('row, summary and bulk marks share progress across routes', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 680);
    addTearDown(tester.view.reset);
    final fixture = AccountFixture();
    await fixture.init();
    await tester.pumpWidget(
      discoveryHost<AuthContainerOutputScope>(
        _Auth(fixture.history),
        ReleaseProgress(
          release: _release,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: EpisodeProgressActions(release: _release),
              ),
              ReleaseEpisodesLayout(releaseModel: _release),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Просмотрено 0 из 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Действия с эпизодом').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Отметить просмотренной'));
    await tester.pumpAndSettle();
    expect(find.text('Продолжить · серия 2'), findsOneWidget);
    expect(find.byTooltip('Просмотрено'), findsOneWidget);
    await tester.tap(find.byTooltip('Свернуть список серий'));
    await tester.pumpAndSettle();
    expect(find.byType(EpisodeMarkButton), findsNothing);
    await tester.tap(find.byTooltip('Развернуть список серий'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Просмотрено 1 из 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Отметить все просмотренными'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Просмотрено'), findsNWidgets(2));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    final popped = navigator.push<void>(
      MaterialPageRoute(builder: (_) => const Scaffold()),
    );
    await tester.pumpAndSettle();
    await fixture.history.create().remove(['episode-2']);
    navigator.pop();
    await tester.pumpAndSettle();
    await popped;
    expect(find.text('Продолжить · серия 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await fixture.dispose();
  });
}
