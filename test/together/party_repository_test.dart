import 'dart:async';
import 'dart:convert';

import 'package:aniliberty_multiplatform/src/features/together/data/party_channel.dart';
import 'package:aniliberty_multiplatform/src/features/together/data/party_repository.dart';
import 'package:aniliberty_multiplatform/src/features/together/domain/watch_party.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../account/account_fixture.dart';

const _base = '/anime/watch-party';
const _room = 'AB0C1';
const _presence = 'presence-release.watch-party.$_room';
const _episode = 'test-episode';
const _host = 'fixture-host-only';
const _signature = {
  'auth': 'fixture-signature',
  'channel_data': '{"user_id":"1","user_info":{"name":"Alice"}}',
};
const _state = {
  'seq': 2,
  'at': 100000,
  'position': 10.25,
  'rate': 1.5,
  'phase': 'playing',
  'episode': {
    'id': _episode,
    'release': {'name': 'Example'},
  },
};
const _invitation = {
  'code': _room,
  'state': _state,
  'members_count': 2,
  'host': {'name': 'Alice'},
};

void main() {
  test('room codes match the form alphabet and reject path fragments', () {
    expect(roomCode('  ab-ocI '), _room);
    expect(roomCode('ab0cl'), _room);
    for (final value in ['abcd', 'ABCDE1', 'UUUUU', 'A/B.C', 'АВСДЕ', '']) {
      expect(roomCode(value), isNull, reason: value);
    }
  });

  test('server time applies only to playing and clamps to the duration', () {
    final current = decodePartyState(_state);
    expect(current.title, 'Example');
    expect(current.episodeId, _episode);
    expect(
      current.positionAt(102000, Duration.zero),
      const Duration(milliseconds: 13250),
    );
    expect(current.positionAt(99000, Duration.zero), current.position);
    expect(
      current.positionAt(102000, const Duration(seconds: 11)),
      const Duration(seconds: 11),
    );
    for (final phase in ['paused', 'starting', 'browsing']) {
      final stopped = decodePartyState({..._state, 'phase': phase});
      expect(stopped.positionAt(102000, Duration.zero), stopped.position);
    }
    for (final invalid in [
      {'phase': 'unknown'},
      {'seq': -1},
      {'at': -1},
      {'position': -1},
      {'position': double.nan},
      {'position': 1e308},
      {'rate': double.infinity},
      {'rate': 0},
      {
        'episode': {'id': '../invalid'},
      },
    ]) {
      expect(
        () => decodePartyState({..._state, ...invalid}),
        throwsFormatException,
      );
    }
  });

  test('Pusher uses the advertised idle period and accepts a pong', () async {
    final socket = _Socket()..idleSeconds = 1;
    final channel = PartyChannel(socket, _room, (_, _) async => _signature);
    await channel.connect();
    addTearDown(channel.close);
    await socket.ping.future.timeout(const Duration(seconds: 3));
    expect(socket.messages.lastOrNull, {'event': 'pusher:ping', 'data': {}});
    socket.send('pusher:pong', const {}, channel: null);
    await Future<void>.delayed(Duration.zero);
    expect(socket.listening, isTrue);
    await channel.close();
    expect(socket.closeCount, 1);
  });

  test(
    'premature success cannot bypass authorization or supply members',
    () async {
      final started = Completer<void>();
      final authorize = Completer<Map<String, String>>();
      final socket = _Socket();
      final channel = PartyChannel(socket, _room, (_, _) {
        started.complete();
        return authorize.future;
      });
      final connecting = channel.connect();
      await started.future;
      socket.send('pusher_internal:subscription_succeeded', const {
        'presence': {
          'hash': {
            '3': {'name': 'Premature'},
          },
        },
      });
      await Future<void>.delayed(Duration.zero);
      expect(socket.messages, isEmpty);
      authorize.complete(_signature);
      await connecting;
      final first = await channel.events.first;
      expect(
        first,
        isA<PartyMembers>().having((event) => event.names, 'names', {
          '1': 'Alice',
        }),
      );
      await channel.close();
    },
  );

  group('local HTTP and WebSocket integration', () {
    late _Fixture fixture;
    setUp(() async {
      fixture = _Fixture();
      await fixture.init();
    });
    tearDown(() => fixture.dispose());

    test('preview normalizes the room code and does not subscribe', () async {
      final invitation = await fixture.repository.preview('ab-oCl');
      expect(invitation.code, _room);
      expect(invitation.host, 'Alice');
      expect(invitation.count, 2);
      expect(invitation.state.sequence, 2);
      expect(fixture.requests.single.path, '$_base/rooms/$_room');
      expect(fixture.endpoint, isNull);
      await expectLater(
        fixture.repository.preview('bad'),
        throwsA(PartyFailure.missing),
      );
      expect(fixture.requests, hasLength(1));
    });

    test(
      'guest handshake handles presence snapshots, updates, ping and end',
      () async {
        final session = await fixture.repository.join(_room);
        addTearDown(session.connection.close);
        final received = session.connection.events.toList();
        expect(fixture.endpoint?.scheme, 'wss');
        expect(fixture.endpoint?.queryParameters['protocol'], '7');
        expect(fixture.authorization.data, {
          'socket_id': '10.7',
          'channel_name': _presence,
        });
        expect(
          fixture.authorization.headers.containsKey('Authorization'),
          isFalse,
        );
        expect(fixture.socket.messages.single, {
          'event': 'pusher:subscribe',
          'data': {'channel': _presence, ..._signature},
        });
        final socket = fixture.socket
          ..send('pusher:ping', const {})
          ..send('pusher_internal:member_added', const {
            'user_id': 2,
            'user_info': {'name': 'Bob'},
          })
          ..send('pusher_internal:member_removed', const {'user_id': '1'})
          ..send('state', {..._state, 'seq': 8}, channel: 'another-room')
          ..send('state', {..._state, 'seq': 4}, encode: false)
          ..send('state', {..._state, 'seq': 5, 'phase': 'paused'})
          ..send('ended', const {});
        await Future<void>.delayed(Duration.zero);
        await expectLater(
          session.connection.publish(session.room.state),
          throwsA(PartyFailure.denied),
        );
        await session.connection.close(endRoom: true);
        final events = await received;
        expect(events.whereType<PartyMembers>().map((event) => event.names), [
          {'1': 'Alice'},
          {'1': 'Alice', '2': 'Bob'},
          {'2': 'Bob'},
        ]);
        expect(
          events.whereType<PartyUpdated>().map((event) => event.state.sequence),
          [4, 5],
        );
        expect(events.lastOrNull, isA<PartyEnded>());
        expect(socket.messages.lastOrNull, {
          'event': 'pusher:pong',
          'data': {},
        });
        expect(socket.closeCount, 1);
        expect(
          fixture.requests.map((request) => request.method),
          isNot(contains(anyOf('PUT', 'DELETE'))),
        );
      },
    );

    test('only authenticated HTTP calls carry the host token', () async {
      await fixture.account.login();
      final session = await fixture.repository.create(_episode);
      addTearDown(session.connection.close);
      expect(fixture.requests.first.path, '$_base/rooms');
      expect(fixture.requests.first.method, 'POST');
      expect(fixture.requests.first.data, {'release_episode_id': _episode});
      expect(fixture.authorization.data, {
        'socket_id': '10.7',
        'channel_name': _presence,
        'host_token': _host,
      });
      expect(
        fixture.authorization.headers['Authorization'],
        'Bearer test-token',
      );
      await session.connection.publish(session.room.state);
      final update = fixture.requests.last;
      expect(update.path, '$_base/rooms/$_room/state');
      expect(update.method, 'PUT');
      expect(update.data, {
        'host_token': _host,
        'state': {
          'seq': 3,
          'rate': 1.5,
          'phase': 'playing',
          'position': 10.25,
          'release_episode_id': _episode,
        },
      });
      await session.connection.close(endRoom: true);
      await session.connection.close(endRoom: true);
      await expectLater(
        session.connection.publish(session.room.state),
        throwsA(PartyFailure.denied),
      );
      expect(fixture.requests.where((r) => r.method == 'DELETE'), hasLength(1));
      expect(fixture.requests.last.path, '$_base/rooms/$_room');
      expect(fixture.requests.last.data, {'host_token': _host});
      for (final secret in [_host, 'test-token']) {
        expect(
          fixture.requests.every(
            (request) => !request.uri.toString().contains(secret),
          ),
          isTrue,
        );
        expect(fixture.endpoint.toString(), isNot(contains(secret)));
        expect(jsonEncode(fixture.socket.messages), isNot(contains(secret)));
      }
      expect(fixture.socket.closeCount, 1);
    });

    test(
      'join refuses mismatched invitations before opening a socket',
      () async {
        fixture.preview = {..._invitation, 'code': 'OTHER'};
        await expectLater(
          fixture.repository.join(_room),
          throwsFormatException,
        );
        expect(fixture.endpoint, isNull);
      },
    );

    test(
      'room refusals stay distinct and leave the account signed in',
      () async {
        await fixture.account.login();
        for (final (status, code, error) in [
          (404, 'ROOM_IS_NOT_FOUND', PartyFailure.missing),
          (409, 'ROOM_IS_FULL', PartyFailure.full),
          (409, 'ROOM_IS_BUSY', PartyFailure.roomBusy),
          (422, 'CHANNEL_IS_NOT_A_ROOM', PartyFailure.denied),
          (409, 'CHANNEL_IS_UNAVAILABLE', PartyFailure.unavailable),
          (429, 'TOO_MANY_REQUESTS', PartyFailure.busy),
          (401, 'UNAUTHORIZED', PartyFailure.denied),
          (403, 'EPISODE_IS_UNAVAILABLE', PartyFailure.denied),
          (503, 'UNKNOWN', PartyFailure.unavailable),
        ]) {
          fixture
            ..previewStatus = status
            ..preview = {'code': code};
          await expectLater(fixture.repository.join(_room), throwsA(error));
          expect(fixture.account.tokens.value, 'test-token');
        }
        expect(fixture.endpoint, isNull);
      },
    );

    test('host cleans up the room after authorization fails', () async {
      fixture.authStatus = 403;
      await expectLater(
        fixture.repository.create(_episode),
        throwsA(PartyFailure.denied),
      );
      expect(fixture.requests.last.method, 'DELETE');
      expect(fixture.requests.last.data, {'host_token': _host});
      expect(fixture.socket.closeCount, 1);
      expect(fixture.socket.messages, isEmpty);
    });

    test('a guest rejected by the channel cannot delete the room', () async {
      fixture.socket.reject = true;
      await expectLater(
        fixture.repository.join(_room),
        throwsA(PartyFailure.denied),
      );
      await Future<void>.delayed(Duration.zero);
      expect(fixture.socket.closeCount, 1);
      expect(
        fixture.requests.map((request) => request.method),
        isNot(contains('DELETE')),
      );
    });

    test(
      'server denial reports one failure and cancels all socket listeners',
      () async {
        final session = await fixture.repository.join(_room);
        final events = expectLater(
          session.connection.events,
          emitsInOrder([
            isA<PartyMembers>(),
            emitsError(PartyFailure.denied),
            emitsDone,
          ]),
        );
        fixture.socket.send('pusher:error', const {
          'code': 4009,
        }, channel: null);
        await events;
        await session.connection.close();
        expect(fixture.socket.closeCount, 1);
        expect(fixture.socket.listening, isFalse);
      },
    );

    test('a guest refreshes the preview after authorization and recovers after loss', () async {
      fixture.latest = {
        ..._invitation,
        'state': {..._state, 'seq': 8},
      };
      final session = await fixture.repository.join(_room);
      addTearDown(session.connection.close);
      expect(session.room.state.sequence, 8);
      final updated = session.connection.events
          .where((event) => event is PartyUpdated)
          .first;
      fixture.latest = {
        ..._invitation,
        'state': {..._state, 'seq': 12},
      };
      await fixture.socket.disconnect();
      final state = await updated.timeout(const Duration(seconds: 5));
      expect(
        state,
        isA<PartyUpdated>().having((event) => event.state.sequence, 'seq', 12),
      );
      expect(
        fixture.requests.where((r) => r.path.endsWith('/auth')),
        hasLength(2),
      );
      expect(fixture.resumed.listening, isTrue);
      await session.connection.close();
      expect(fixture.resumed.closeCount, 1);
      expect(fixture.socket.closeCount, 1);
    });

    test('outdated state refreshes the sequence once and preserves the new baseline', () async {
      final session = await fixture.repository.create(_episode);
      addTearDown(session.connection.close);
      fixture
        ..stale = true
        ..preview = {
          ..._invitation,
          'state': {..._state, 'seq': 17},
        };
      await session.connection.publish(session.room.state);
      await session.connection.publish(session.room.state);
      expect(
        [
          for (final request in fixture.requests)
            if (request.data case {'state': {'seq': final int sequence}})
              sequence,
        ],
        [3, 18, 19],
      );
      expect(
        fixture.requests.where(
          (r) => r.method == 'GET' && r.path.endsWith(_room),
        ),
        hasLength(1),
      );
    });

    test('session change prevents deferred host updates', () async {
      final session = await fixture.repository.create(_episode);
      addTearDown(session.connection.close);
      await fixture.account.login();
      await expectLater(
        session.connection.publish(session.room.state),
        throwsA(isA<PartyFailure>()),
      );
      expect(
        fixture.requests.map((request) => request.method),
        isNot(contains('PUT')),
      );
    });
  });
}

/// All requests go through the project's authentication interceptor and then
/// resolve locally. Even unexpected paths have no network fallback.
class _Fixture {
  final account = AccountFixture();
  final socket = _Socket();
  final resumed = _Socket();
  Uri? endpoint;
  int authStatus = 200;
  bool stale = false;
  Object? latest;
  int previewStatus = 200;
  Object? preview = _invitation;
  List<RequestOptions> get requests => account.requests;
  RequestOptions get authorization =>
      requests.singleWhere((request) => request.path == '$_base/auth');

  PartyRepository get repository => PartyRepository(
    client: account.coreV2,
    session: account.auth.session,
    connect: (uri) {
      final first = endpoint == null;
      endpoint = uri;
      return first ? socket : resumed;
    },
  );

  Future<void> init() async {
    await account.init();
    final interceptors = account.coreV2.interceptors;
    interceptors.insert(
      interceptors.indexOf(account.interceptor) + 1,
      InterceptorsWrapper(onRequest: _respond),
    );
  }

  void _respond(RequestOptions request, RequestInterceptorHandler handler) {
    if (request.path == '$_base/auth' && latest != null) preview = latest;
    final (status, data) = switch ((request.method, request.path)) {
      ('POST', '$_base/rooms') => (
        201,
        {'code': _room, 'state': _state, 'host_token': _host},
      ),
      ('GET', '$_base/rooms/$_room') => (previewStatus, preview),
      ('GET', '$_base/time') => (
        200,
        {'now': DateTime.now().millisecondsSinceEpoch},
      ),
      ('POST', '$_base/auth') => (authStatus, _signature),
      ('PUT', '$_base/rooms/$_room/state') when stale => (
        409,
        {'code': 'STATE_IS_OUTDATED'},
      ),
      ('PUT', '$_base/rooms/$_room/state') ||
      ('DELETE', '$_base/rooms/$_room') => (204, null),
      _ => (500, null),
    };
    if (request.method == 'PUT') stale = false;
    account
      ..status = status
      ..response = data;
    handler.next(request);
  }

  Future<void> dispose() async {
    await socket.disconnect();
    await resumed.disconnect();
    await account.dispose();
  }
}

class _Socket extends Fake implements WebSocketChannel {
  int idleSeconds = 120;
  final ping = Completer<void>();
  late final _input = StreamController<Object?>.broadcast(
    onListen: () {
      send('pusher:connection_established', {
        'socket_id': '10.7',
        'activity_timeout': idleSeconds,
      }, channel: null);
    },
  );
  final messages = <Object?>[];
  int closeCount = 0;
  bool reject = false;
  bool get listening => _input.hasListener;
  @override
  Future<void> get ready => Future<void>.value();
  @override
  Stream<Object?> get stream => _input.stream;
  @override
  WebSocketSink get sink => _Sink(this);

  void send(
    String event,
    Object data, {
    String? channel = _presence,
    bool encode = true,
  }) {
    _input.add(
      jsonEncode({
        'event': event,
        if (channel != null) 'channel': channel,
        'data': encode ? jsonEncode(data) : data,
      }),
    );
  }

  Future<void> disconnect() async {
    if (!_input.isClosed) await _input.close();
  }
}

class _Sink extends Fake implements WebSocketSink {
  final _Socket socket;
  _Sink(this.socket);

  @override
  void add(Object? value) {
    if (value is! String) throw const FormatException('Expected text');
    final Object? envelope = jsonDecode(value);
    socket.messages.add(envelope);
    if (envelope case {'event': 'pusher:ping'} when !socket.ping.isCompleted) {
      socket.ping.complete();
    }
    if (envelope case {'event': 'pusher:subscribe'}) {
      if (socket.reject) {
        socket.send('pusher:error', const {'code': 4009}, channel: null);
      } else {
        socket.send('pusher_internal:subscription_succeeded', const {
          'presence': {
            'count': 1,
            'ids': ['1'],
            'hash': {
              '1': {'name': 'Alice'},
            },
          },
        });
      }
    }
  }

  @override
  Future<void> close([int? closeCode, String? closeReason]) async {
    socket.closeCount++;
    await socket.disconnect();
  }
}
