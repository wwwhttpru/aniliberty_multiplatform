import 'dart:async';
import 'dart:math' as math;

import 'package:aniliberty_multiplatform/src/features/auth/data/interceptor/auth_interceptor.dart';
import 'package:aniliberty_multiplatform/src/features/together/data/party_channel.dart';
import 'package:aniliberty_multiplatform/src/features/together/domain/watch_party.dart';
import 'package:dio/dio.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Mirrors /together. Never put host authorization in links or durable storage.
final class PartyRepository implements WatchPartyRepository {
  static const _base = '/anime/watch-party';
  final Dio _client;
  final Object _session;
  final WebSocketChannel Function(Uri) _connect;
  PartyRepository({
    required this._client,
    required this._session,
    this._connect = WebSocketChannel.connect,
  });

  Future<Object?> _request(
    String path, {
    String method = 'GET',
    Map<String, Object>? body,
    CancelToken? cancellation,
  }) async {
    try {
      final result = await _client.request<Object?>(
        '$_base/$path',
        data: body,
        cancelToken: cancellation,
        queryParameters: method == 'GET'
            ? {'_': DateTime.now().microsecondsSinceEpoch}
            : null,
        options: Options(
          method: method,
          followRedirects: false,
          extra: {AuthInterceptor.sessionKey: _session},
          validateStatus: (status) =>
              status != null && status >= 200 && status < 500,
        ),
      );
      if ((result.statusCode ?? 500) < 300) return result.data;
      final data = result.data;
      final code = data is Map<String, Object?> ? data['code'] : null;
      throw switch ((result.statusCode, code)) {
        (_, 'ROOM_IS_NOT_FOUND') => PartyFailure.missing,
        (_, 'ROOM_IS_FULL') => PartyFailure.full,
        (_, 'STATE_IS_OUTDATED') => PartyFailure.outdated,
        (_, 'ROOM_IS_BUSY') ||
        (_, 'NO_FREE_ROOM_CODE') => PartyFailure.roomBusy,
        (_, 'CHANNEL_IS_UNAVAILABLE') => PartyFailure.unavailable,
        (429, _) || (_, 'TOO_MANY_REQUESTS') => PartyFailure.busy,
        (401, _) ||
        (403, _) ||
        (_, 'CHANNEL_IS_NOT_A_ROOM') ||
        (_, 'EPISODE_IS_UNAVAILABLE') => PartyFailure.denied,
        (404, _) => PartyFailure.missing,
        _ => PartyFailure.unavailable,
      };
    } on DioException catch (error, stack) {
      final failure = CancelToken.isCancel(error)
          ? PartyFailure.denied
          : PartyFailure.unavailable;
      Error.throwWithStackTrace(failure, stack);
    }
  }

  @override
  Future<Invitation> preview(String code) => _preview(code);

  Future<Invitation> _preview(String code, {CancelToken? cancellation}) async {
    final normalized = roomCode(code);
    if (normalized == null) throw PartyFailure.missing;
    final data = await _request(
      'rooms/$normalized',
      cancellation: cancellation,
    );
    if (data
        case {
          'code': final String actual,
          'state': final Object state,
          'host': final Map<String, Object?> host,
        }
        when actual == normalized) {
      final name = host['name'];
      final count = data['members_count'];
      return Invitation(
        code: actual,
        state: decodePartyState(state),
        host: name is String ? name : '',
        count: count is int ? count : null,
      );
    }
    throw const FormatException('Invalid invitation');
  }

  @override
  Future<PartySession> create(String episodeId) async {
    final data = await _request(
      'rooms',
      method: 'POST',
      body: {'release_episode_id': episodeId},
    );
    if (data
        case {
          'code': final String code,
          'host_token': final String hostToken,
          'state': final Object state,
        }
        when roomCode(code) == code && hostToken.isNotEmpty) {
      try {
        return await _open(
          Invitation(code: code, state: decodePartyState(state)),
          hostToken,
        );
      } on Object {
        try {
          await _end(code, hostToken);
        } on PartyFailure {
          // Preserve the original connection failure.
        }
        rethrow;
      }
    }
    throw const FormatException('Invalid room');
  }

  @override
  Future<PartySession> join(String code) async =>
      _open(await preview(code), null);

  Future<int> _clockOffset() async {
    final start = DateTime.now().millisecondsSinceEpoch;
    final result = await _request('time');
    final end = DateTime.now().millisecondsSinceEpoch;
    if (result case {'now': final int now}) return now - (start + end) ~/ 2;
    throw const FormatException('Invalid server clock');
  }

  Future<void> _end(String code, String token) async {
    await _request(
      'rooms/$code',
      method: 'DELETE',
      body: {'host_token': token},
    );
  }

  Future<PartySession> _open(Invitation room, String? token) async {
    final offset = await _clockOffset();
    final connection = _Connection(this, room, token);
    try {
      final current = await connection.connect();
      return (room: current, clockOffset: offset, connection: connection);
    } on Object {
      await connection.close();
      rethrow;
    }
  }

  PartyChannel _channel(String code, String? token, CancelToken cancellation) {
    final socket = _connect(partyEndpoint);
    return PartyChannel(socket, code, (id, name) async {
      final data = await _request(
        'auth',
        method: 'POST',
        cancellation: cancellation,
        body: {
          'socket_id': id,
          'channel_name': name,
          if (token != null) 'host_token': token,
        },
      );
      if (data
          case {'auth': final String auth, 'channel_data': final String member}
          when auth.isNotEmpty && member.isNotEmpty) {
        return {'auth': auth, 'channel_data': member};
      }
      throw PartyFailure.denied;
    });
  }
}

/// One stable event stream for the life of a room. A new transport always
/// performs its own presence authorization, including after a disconnection.
final class _Connection implements PartyConnection {
  static const _delays = [1, 2, 5, 10, 30];

  final PartyRepository _repository;
  final _events = StreamController<PartyEvent>();
  final _cancellation = CancelToken();
  Invitation _room;
  String? _hostToken;
  int _lastSequence;
  int _attempt = 0;
  int _publication = 0;
  PartyChannel? _channel;
  StreamSubscription<PartyEvent>? _subscription;
  Timer? _retry;
  Future<void>? _closing;

  _Connection(this._repository, this._room, this._hostToken)
    : _lastSequence = _room.state.sequence;

  @override
  Stream<PartyEvent> get events => _events.stream;

  bool get _closed => _cancellation.isCancelled;

  Future<Invitation> connect({bool reconnect = false}) async {
    final channel = _repository._channel(_room.code, _hostToken, _cancellation);
    _channel = channel;
    try {
      await channel.connect();
      // The socket buffers events while HTTP fills the gap since preview.
      if (_hostToken == null || reconnect) {
        final latest = await _refresh();
        if (_closed) throw PartyFailure.disconnected;
        _room = latest;
        _lastSequence = math.max(_lastSequence, latest.state.sequence);
        if (reconnect) _events.add(PartyUpdated(latest.state));
      }
      if (_closed) throw PartyFailure.disconnected;
      _attempt = 0;
      _subscription = channel.events.listen(
        _receive,
        onError: _lost,
        cancelOnError: true,
      );
      return _room;
    } on Object {
      await channel.close();
      rethrow;
    }
  }

  Future<Invitation> _refresh() => _repository._preview(
    _room.code,
    cancellation: _cancellation,
  );

  void _receive(PartyEvent event) {
    if (_closed) return;
    if (event case PartyUpdated(:final state)) {
      if (state.sequence <= _lastSequence) return;
      _lastSequence = state.sequence;
    }
    _events.add(event);
    if (event is PartyEnded) unawaited(close());
  }

  void _lost(Object error, StackTrace stack) {
    if (_closed) return;
    if (error == PartyFailure.missing) {
      _receive(const PartyEnded());
      return;
    }
    final delay = _delays.elementAtOrNull(_attempt);
    final terminal = error == PartyFailure.denied || error == PartyFailure.full;
    if (terminal || delay == null) {
      _events.addError(terminal ? error : PartyFailure.disconnected, stack);
      unawaited(close());
      return;
    }
    _attempt++;
    _retry = Timer(Duration(seconds: delay), () => unawaited(_reconnect()));
  }

  Future<void> _reconnect() async {
    if (_closed) return;
    try {
      await connect(reconnect: true);
    } on Object catch (error, stack) {
      _lost(error, stack);
    }
  }

  @override
  Future<void> publish(PartyState state) async {
    final token = _hostToken;
    if (token == null) throw PartyFailure.denied;
    final revision = ++_publication;
    _lastSequence = math.max(_lastSequence + 1, state.sequence);
    try {
      await _send(token, state, _lastSequence);
    } on PartyFailure catch (failure) {
      if (failure != PartyFailure.outdated || _closed) rethrow;
      // Rebase at most once and never replay an obsolete playback command.
      if (revision != _publication) return;
      final latest = await _refresh();
      if (_closed || revision != _publication) return;
      _lastSequence = math.max(_lastSequence, latest.state.sequence) + 1;
      await _send(token, state, _lastSequence);
    }
  }

  Future<void> _send(String token, PartyState state, int sequence) async {
    await _repository._request(
      'rooms/${_room.code}/state',
      method: 'PUT',
      cancellation: _cancellation,
      body: {
        'host_token': token,
        'state': {
          'seq': sequence,
          'rate': state.rate,
          'phase': state.phase.name,
          'position': state.position.inMilliseconds / 1000,
          'release_episode_id': state.episodeId,
        },
      },
    );
  }

  @override
  Future<void> close({bool endRoom = false}) =>
      _closing ??= _shutdown(endRoom: endRoom);

  Future<void> _shutdown({required bool endRoom}) async {
    final token = _hostToken;
    _hostToken = null;
    _retry?.cancel();
    _cancellation.cancel();
    unawaited(_events.close());
    await _subscription?.cancel();
    await _channel?.close();
    _channel = null;
    _subscription = null;
    if (endRoom && token != null) await _repository._end(_room.code, token);
  }
}
