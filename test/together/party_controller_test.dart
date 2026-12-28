import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/together/domain/watch_party.dart';
import 'package:aniliberty_multiplatform/src/features/together/widget/party_controller.dart';
import 'package:aniliberty_multiplatform/src/features/together/widget/party_screen.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _tick = Duration(milliseconds: 500);

PartyState _state({
  int sequence = 1,
  String id = 'one',
  int seconds = 10,
  double rate = 1,
  PartyPhase phase = PartyPhase.paused,
  int at = 1000,
}) => PartyState(
  sequence: sequence,
  episodeId: id,
  atMillis: at,
  position: Duration(seconds: seconds),
  rate: rate,
  phase: phase,
);

class _Connection implements PartyConnection {
  final incoming = StreamController<PartyEvent>(onCancel: () async {});
  final sent = <PartyState>[];
  void Function(PartyEvent)? relay;
  final endings = <bool>[];
  Completer<void>? wait;
  PartyFailure? failure;

  @override
  Stream<PartyEvent> get events => incoming.stream;

  @override
  Future<void> publish(PartyState state) async {
    sent.add(state);
    if (wait case final pending?) await pending.future;
    if (failure case final error?) throw error;
    relay?.call(PartyUpdated(state));
  }

  @override
  Future<void> close({bool endRoom = false}) async {
    endings.add(endRoom);
    if (endRoom) relay?.call(const PartyEnded());
    // A canceled opening may close the transport before it has a listener.
    unawaited(incoming.close());
  }

  PartySession room({PartyState? state, int offset = 0}) => (
    room: Invitation(code: 'ABCDE', state: state ?? _state()),
    connection: this,
    clockOffset: offset,
  );
}

class _Repository implements WatchPartyRepository {
  PartySession result;
  Completer<PartySession>? opening;
  Completer<Invitation>? previewResult;
  final previews = <String>[];
  PartyFailure? failure;
  final created = <String>[];
  final joined = <String>[];

  _Repository(this.result);

  Future<PartySession> _open() async {
    if (failure case final error?) throw error;
    if (opening case final pending?) return pending.future;
    return result;
  }

  @override
  Future<Invitation> preview(String code) async {
    previews.add(code);
    if (previewResult case final pending?) return pending.future;
    return Invitation(code: code, state: result.room.state, host: 'Host');
  }

  @override
  Future<PartySession> create(String episodeId) {
    created.add(episodeId);
    return _open();
  }

  @override
  Future<PartySession> join(String code) {
    joined.add(code);
    return _open();
  }
}

class _Player extends Fake implements PlaybackSession {
  final seeks = <Duration>[];
  Completer<void>? changingRate;
  bool failSeek = false;

  Duration position = Duration.zero;
  bool playing = false;
  bool buffering = false;
  double speed = 1;

  @override
  VideoPlayerState get value => VideoPlayerState(
    position: position,
    duration: const Duration(minutes: 1),
    volume: 1,
    playbackSpeed: speed,
    aspectRatio: 16 / 9,
    isInitialized: true,
    isPlaying: playing,
    isBuffering: buffering,
    isCompleted: false,
    hasError: false,
  );
  @override
  Future<void> play() async => playing = true;
  @override
  Future<void> pause() async => playing = false;

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    if (changingRate case final pending?) await pending.future;
    this.speed = speed;
  }

  @override
  Future<void> seekTo(Duration target) async {
    if (failSeek) throw const FormatException('Test failed seek');
    seeks.add(target);
    position = target;
  }
}

class _Fixture {
  final connection = _Connection();
  late final repository = _Repository(connection.room());
  final navigation = <String>[];
  final player = _Player();
  int now = 1000;
  late final controller = PartyController(
    repository: () => repository,
    navigate: navigation.add,
    now: () => now,
  );
}

void _scenario(
  String description,
  Future<void> Function(WidgetTester tester, _Fixture fixture) body,
) {
  testWidgets(description, (tester) async {
    final fixture = _Fixture();
    await tester.pumpWidget(const SizedBox.shrink());
    try {
      await body(tester, fixture);
    } finally {
      fixture.controller.dispose();
      await tester.pump();
      expect(fixture.connection.incoming.hasListener, isFalse);
    }
  });
}

Widget _panel(_Fixture fixture, {String? code, String? episodeId}) =>
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PartyPanel(
            controller: fixture.controller,
            code: code,
            episodeId: episodeId,
          ),
        ),
      ),
    );

void main() {
  _scenario(
    'two linked players agree on transport, episode changes and room closure',
    (tester, host) async {
      final guest = _Fixture();
      host.connection.relay = guest.connection.incoming.add;
      try {
        await guest.controller.join('ABCDE');
        guest.controller.attach('one', guest.player);
        host.player
          ..position = const Duration(seconds: 21)
          ..speed = 1.5
          ..playing = true;
        host.controller.attach('one', host.player);
        await host.controller.start('one');
        await tester.pump();
        expect(guest.player.position, host.player.position);
        expect(guest.player.playing, isTrue);
        expect(guest.player.speed, 1.5);

        await host.player.pause();
        await host.player.seekTo(const Duration(seconds: 32));
        await tester.pump(_tick);
        expect(guest.player.playing, isFalse);
        expect(guest.player.position, host.player.position);

        final next = _Player()..position = const Duration(seconds: 7);
        host.controller
          ..detach(host.player)
          ..attach('two', next);
        await tester.pump(_tick);
        expect(guest.navigation, ['one', 'two']);
        final following = _Player();
        guest.controller
          ..detach(guest.player)
          ..attach('two', following);
        await tester.pump(_tick);
        expect(following.position, next.position);
        expect(guest.connection.sent, isEmpty);

        await host.controller.leave();
        await tester.pump();
        expect(guest.controller.code, isNull);
        expect(host.connection.endings, [true]);
        expect(guest.connection.endings, [false]);
      } finally {
        host.connection.relay = null;
        guest.controller.dispose();
        await tester.pump();
      }
    },
  );

  _scenario('a room link previews the host but waits for explicit consent', (
    tester,
    f,
  ) async {
    await tester.pumpWidget(_panel(f, code: 'abc-de'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ведущий — Host'), findsOneWidget);
    expect(f.repository.previews, ['ABCDE']);
    expect(f.repository.joined, isEmpty);
    expect(f.navigation, isEmpty);
    await tester.tap(find.text('Присоединиться'));
    await tester.pumpAndSettle();
    expect(f.repository.joined, ['ABCDE']);
    expect(f.navigation, ['one']);
    await tester.tap(find.text('Покинуть комнату'));
    await tester.pumpAndSettle();
    expect(f.connection.endings, [false]);
  });

  _scenario('invalid codes stay local and editing discards stale previews', (
    tester,
    f,
  ) async {
    await tester.pumpWidget(_panel(f));
    await tester.enterText(find.byType(TextField), 'ABCDU');
    await tester.tap(find.text('Найти комнату'));
    await tester.pumpAndSettle();
    expect(f.repository.previews, isEmpty);
    final pending = Completer<Invitation>();
    f.repository.previewResult = pending;
    await tester.enterText(find.byType(TextField), 'abcde');
    await tester.tap(find.text('Найти комнату'));
    await tester.pump();
    expect(f.repository.previews, ['ABCDE']);
    await tester.enterText(find.byType(TextField), '12345');
    pending.complete(f.connection.room().room);
    await tester.pumpAndSettle();
    expect(find.text('Присоединиться'), findsNothing);
    expect(find.text('12345'), findsOneWidget);
    f.repository.previewResult = null;
    await tester.pumpWidget(_panel(f, code: '56789'));
    await tester.pumpAndSettle();
    expect(find.text('Комната 56789'), findsOneWidget);
    expect(f.repository.joined, isEmpty);
  });

  _scenario('host can cancel closing the room before confirming once', (
    tester,
    f,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => Dialog(
                  child: PartyPanel(controller: f.controller, episodeId: 'one'),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('Open');
    await tap('Создать комнату');
    expect(f.repository.created, ['one']);
    await tap('Завершить просмотр');
    await tap('Отмена');
    expect(f.connection.endings, isEmpty);
    await tap('Завершить просмотр');
    await tap('Завершить');
    expect(f.connection.endings, [true]);
    expect(find.byType(Dialog), findsNothing);
  });

  _scenario(
    'host publishes playback, pause, seek, speed and episode changes in order',
    (tester, f) async {
      final player = f.player..playing = true;
      final controller = f.controller..attach('one', player);
      await controller.start('one');
      await tester.pump();
      expect(f.repository.created, ['one']);
      expect(controller.hosting, isTrue);
      expect(f.connection.sent.singleOrNull?.phase, PartyPhase.playing);
      f.now += 500;
      player.position = _tick;
      await tester.pump(_tick);
      expect(f.connection.sent, hasLength(1));
      await player.pause();
      await tester.pump(_tick);
      expect(f.connection.sent.lastOrNull?.phase, PartyPhase.paused);
      await player.seekTo(const Duration(seconds: 18));
      await tester.pump(_tick);
      expect(
        f.connection.sent.lastOrNull?.position,
        const Duration(seconds: 18),
      );
      await player.setPlaybackSpeed(1.5);
      await tester.pump(_tick);
      expect(f.connection.sent.lastOrNull?.rate, 1.5);
      controller.detach(player);
      await tester.pump(_tick);
      expect(f.connection.sent.lastOrNull?.phase, PartyPhase.browsing);
      controller.attach('two', player);
      await tester.pump();
      expect(f.connection.sent.lastOrNull?.episodeId, 'two');
      expect(f.connection.sent.map((s) => s.sequence), [2, 3, 4, 5, 6, 7]);
      f.connection.incoming.add(
        PartyUpdated(_state(sequence: 50, id: 'ignored')),
      );
      await tester.pump();
      expect(controller.episodeId, 'two');
      expect(f.navigation, isEmpty);
      await controller.leave();
      await tester.pump();
      expect(f.connection.endings, [true]);
      await tester.pump(const Duration(seconds: 16));
      expect(f.connection.sent, hasLength(6));
    },
  );

  _scenario(
    'guest accounts for server time, respects pause and ignores stale updates',
    (tester, f) async {
      f.repository.result = f.connection.room(
        state: _state(phase: PartyPhase.playing, rate: 1.5),
        offset: 2000,
      );
      await f.controller.join('ABCDE');
      expect(f.navigation, ['one']);
      expect(f.controller.hosting, isFalse);
      f.controller.attach('one', f.player);
      await tester.pump();
      expect(f.player.speed, 1.5);
      expect(f.player.position, const Duration(seconds: 13));
      expect(f.player.playing, isTrue);
      f.connection.incoming.add(PartyUpdated(_state(sequence: 2, seconds: 4)));
      await tester.pump();
      expect(f.player.playing, isFalse);
      expect(f.player.speed, 1);
      expect(f.player.position, const Duration(seconds: 4));
      f.connection.incoming.add(PartyUpdated(_state(id: 'stale', seconds: 50)));
      await tester.pump();
      expect(f.navigation, ['one']);
      expect(f.player.position, const Duration(seconds: 4));
      expect(f.connection.sent, isEmpty);
      await f.controller.leave();
      await tester.pump();
      expect(f.connection.endings, [false]);
      expect(f.controller.code, isNull);
      expect(f.controller.episodeId, isNull);
    },
  );

  _scenario(
    'guest does not fight buffering or small drift and resumes following on demand',
    (tester, f) async {
      f.player.buffering = true;
      await f.controller.join('ABCDE');
      f.controller.attach('one', f.player);
      await tester.pump(_tick);
      expect(f.player.seeks, isEmpty);
      f.player
        ..buffering = false
        ..position = const Duration(milliseconds: 9600);
      await tester.pump(_tick);
      expect(f.player.seeks, isEmpty);
      f.controller.setFollowing(enabled: false);
      f.connection.incoming.add(PartyUpdated(_state(sequence: 2, id: 'two')));
      await tester.pump(_tick);
      expect(f.navigation, ['one']);
      f.controller.setFollowing(enabled: true);
      expect(f.navigation, ['one', 'two']);
      f.controller.attach('two', f.player);
      f.connection.incoming.add(PartyUpdated(_state(sequence: 3, id: 'three')));
      await tester.pump();
      expect(f.navigation, ['one', 'two', 'three']);
      f.controller.detach(f.player);
      f.connection.incoming.add(PartyUpdated(_state(sequence: 4, id: 'four')));
      await tester.pump();
      expect(f.navigation, ['one', 'two', 'three']);
      expect(f.controller.episodeId, 'four');
    },
  );

  _scenario(
    'a guest loading an old episode catches up when its player attaches',
    (tester, f) async {
      await f.controller.join('ABCDE');
      f.connection.incoming.add(PartyUpdated(_state(sequence: 2, id: 'two')));
      await tester.pump();
      f.controller.attach('one', f.player);
      await tester.pump(_tick);
      expect(f.navigation, ['one', 'two']);
      expect(f.player.seeks, isEmpty);
    },
  );

  _scenario('leaving during a speed update cancels subsequent seek and play', (
    tester,
    f,
  ) async {
    final changing = Completer<void>();
    f.player.changingRate = changing;
    f.repository.result = f.connection.room(
      state: _state(phase: PartyPhase.playing, rate: 2),
    );
    await f.controller.join('ABCDE');
    f.controller.attach('one', f.player);
    await tester.pump();
    await f.controller.leave();
    await tester.pump();
    changing.complete();
    await tester.pump(_tick);
    expect(f.player.seeks, isEmpty);
    expect(f.player.playing, isFalse);
    expect(f.connection.endings, [false]);
  });

  for (final host in [false, true]) {
    _scenario(
      'canceling an opening closes its late connection (host = $host)',
      (tester, f) async {
        final pending = Completer<PartySession>();
        f.repository.opening = pending;
        final request = host
            ? f.controller.start('one')
            : f.controller.join('ABCDE');
        expect(f.controller.busy, isTrue);
        await f.controller.join('duplicate');
        expect(f.repository.created.length + f.repository.joined.length, 1);
        await f.controller.leave();
        await tester.pump();
        pending.complete(f.connection.room());
        await request;
        await tester.pump();
        expect(f.connection.endings, [host]);
        expect(f.navigation, isEmpty);
        expect(f.controller.busy, isFalse);
        expect(f.controller.code, isNull);
        expect(f.controller.notice, isNull);
      },
    );
  }

  _scenario('an old pending broadcast cannot block sync in another room', (
    tester,
    f,
  ) async {
    final publishing = Completer<void>();
    f.connection.wait = publishing;
    f.controller.attach('one', f.player);
    await f.controller.start('one');
    expect(f.connection.sent, hasLength(1));
    await f.controller.leave();
    await tester.pump();
    final second = _Connection();
    f.repository.result = second.room(state: _state(seconds: 37));
    await f.controller.join('ABCDE');
    await tester.pump(_tick);
    final position = f.player.position;
    publishing.complete();
    await tester.pump();
    expect(position, const Duration(seconds: 37));
    expect(f.controller.episodeId, 'one');
    expect(second.sent, isEmpty);
    await f.controller.leave();
    await tester.pump();
    expect(second.endings, [false]);
  });

  _scenario('guest clears transient sync errors after a successful retry', (
    tester,
    f,
  ) async {
    f.player.failSeek = true;
    await f.controller.join('ABCDE');
    f.controller.attach('one', f.player);
    await tester.pump();
    expect(f.controller.notice, isNotNull);
    f.player.failSeek = false;
    await tester.pump(_tick);
    expect(f.player.position, const Duration(seconds: 10));
    expect(f.controller.notice, isNull);
  });

  _scenario('remote end clears members and no longer sends player commands', (
    tester,
    f,
  ) async {
    await f.controller.join('ABCDE');
    f.connection.incoming.add(const PartyMembers({'1': 'Ира', '2': 'Дима'}));
    await tester.pump();
    expect(f.controller.members, ['Ира', 'Дима']);
    f.connection.incoming.add(const PartyEnded());
    await tester.pump();
    expect(f.controller.members, isEmpty);
    expect(f.controller.code, isNull);
    expect(f.controller.notice, 'Ведущий завершил просмотр');
    expect(f.connection.endings, [false]);
    f.controller.attach('one', f.player);
    await tester.pump(_tick);
    expect(f.player.seeks, isEmpty);
  });

  _scenario(
    'offline join can retry, stream failure closes without ending the host room',
    (tester, f) async {
      f.repository.failure = PartyFailure.unavailable;
      await f.controller.join('ABCDE');
      expect(f.controller.busy, isFalse);
      expect(f.controller.notice, PartyFailure.unavailable.message);
      f.repository.failure = null;
      await f.controller.join('ABCDE');
      expect(f.controller.notice, isNull);
      f.connection.incoming.addError(PartyFailure.disconnected);
      await tester.pump();
      expect(f.controller.notice, PartyFailure.disconnected.message);
      expect(f.connection.endings, [false]);
      expect(f.controller.code, isNull);
    },
  );

  _scenario(
    'lost host permissions stop publishing without a second close request',
    (tester, f) async {
      f.connection.failure = PartyFailure.denied;
      await f.controller.start('one');
      await tester.pump(_tick);
      expect(f.controller.code, isNull);
      expect(f.controller.hosting, isFalse);
      expect(f.controller.notice, PartyFailure.denied.message);
      expect(f.connection.sent, hasLength(1));
      expect(f.connection.endings, [false]);
    },
  );
}
