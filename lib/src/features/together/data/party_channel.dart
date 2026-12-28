import 'dart:async';
import 'dart:convert';

import 'package:aniliberty_multiplatform/src/features/together/domain/watch_party.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

typedef AuthorizeParty = Future<Map<String, String>> Function(
  String socketId,
  String channel,
);

/// Public Reverb application identifier from the site's runtime configuration.
/// Every presence subscription independently requires server authorization.
Uri get partyEndpoint => Uri(
  scheme: 'wss',
  host: 'www.aniliberty.top',
  path: '/ws/app/251b16f7c51055dda7847a345c497abf',
  queryParameters: const {
    'protocol': '7',
    'client': 'flutter',
    'version': '1.0',
  },
);

/// Only a server-issued presence signature travels on the WebSocket. The
/// account credentials and host token stay on the authenticated HTTP client.
final class PartyChannel {
  final WebSocketChannel _socket;
  final String _channel;
  final AuthorizeParty _authorize;
  final _events = StreamController<PartyEvent>();
  final _ready = Completer<void>();
  final _members = <String, String>{};
  StreamSubscription<Object?>? _subscription;
  bool _closed = false;
  bool _authorizing = false;
  bool _subscribing = false;
  Duration _idle = const Duration(seconds: 120);
  Timer? _timeout;
  Future<void>? _closing;

  PartyChannel(WebSocketChannel socket, String code, AuthorizeParty authorize)
    : _socket = socket,
      _channel = 'presence-release.watch-party.$code',
      _authorize = authorize;

  Stream<PartyEvent> get events => _events.stream;

  Future<void> connect() async {
    try {
      await _socket.ready.timeout(const Duration(seconds: 10));
      if (_closed) throw PartyFailure.disconnected;
      _subscription = _socket.stream.listen(
        _receive,
        onError: (Object _) => _done(),
        onDone: _done,
      );
      await _ready.future.timeout(const Duration(seconds: 15));
    } on Object {
      await close();
      rethrow;
    }
  }

  void _send(String event, Object data) {
    if (_closed) return;
    try {
      _socket.sink.add(jsonEncode({'event': event, 'data': data}));
    } on Object {
      _done();
    }
  }

  // Pusher protocol v7. Every incoming message is evidence of activity.
  void _watchActivity() {
    _timeout?.cancel();
    _timeout = Timer(_idle, () {
      _timeout = Timer(const Duration(seconds: 30), _done);
      _send('pusher:ping', const <String, Object>{});
    });
  }

  Future<void> _subscribe(String id) async {
    if (_authorizing || _closed) return;
    _authorizing = true;
    try {
      final signature = await _authorize(id, _channel);
      if (_closed) return;
      _subscribing = true;
      _send('pusher:subscribe', {'channel': _channel, ...signature});
    } on Object catch (error, stack) {
      _error(error, stack);
    }
  }

  void _receive(Object? frame) {
    if (_closed) return;
    try {
      if (frame is! String) return;
      final Object? envelope = jsonDecode(frame);
      if (envelope is! Map<String, Object?>) return;
      final name = envelope['event'];
      if (envelope['channel'] case final String channel
          when channel != _channel) {
        return;
      }
      _watchActivity();
      final raw = envelope['data'];
      final Object? data = raw is String && raw.isNotEmpty
          ? jsonDecode(raw)
          : raw;
      if (name == 'pusher:ping') {
        _send('pusher:pong', const <String, Object>{});
        return;
      }
      if (name == 'pusher:error' || name == 'pusher:subscription_error') {
        _error(PartyFailure.denied, StackTrace.current);
        return;
      }
      if (name == 'pusher:connection_established') {
        if (data case {'socket_id': final String id} when id.isNotEmpty) {
          if (data['activity_timeout'] case final int seconds
              when seconds > 0) {
            _idle = Duration(seconds: seconds.clamp(1, 120));
            _watchActivity();
          }
          unawaited(_subscribe(id));
        }
        return;
      }
      if (envelope['channel'] != _channel) return;
      if (!_ready.isCompleted &&
          name != 'pusher_internal:subscription_succeeded') {
        return;
      }
      switch (name) {
        case 'pusher_internal:subscription_succeeded':
          if (!_subscribing || _ready.isCompleted) return;
          if (data case {
            'presence': {'hash': final Map<String, Object?> hash},
          }) {
            for (final entry in hash.entries) {
              _members[entry.key] = _name(entry.value);
            }
          } else {
            throw const FormatException('Invalid presence subscription');
          }
          _ready.complete();
          _publishMembers();
        case 'pusher_internal:member_added':
          if (data case {
            'user_id': final Object id,
            'user_info': final Object info,
          }) {
            _members[id.toString()] = _name(info);
            _publishMembers();
          }
        case 'pusher_internal:member_removed':
          if (data case {'user_id': final Object id}) {
            _members.remove(id.toString());
            _publishMembers();
          }
        case 'state':
          _events.add(PartyUpdated(decodePartyState(data)));
        case 'ended':
          _events.add(const PartyEnded());
      }
    } on FormatException catch (_, stack) {
      // Do not surface the frame or signature in errors.
      _error(PartyFailure.unavailable, stack);
    }
  }

  static String _name(Object? item) => switch (item) {
    {'name': final String name} when name.trim().isNotEmpty => name,
    _ => 'Гость',
  };

  void _publishMembers() =>
      _events.add(PartyMembers(Map.unmodifiable(_members)));

  void _done() => _error(PartyFailure.disconnected, StackTrace.current);

  void _error(Object error, StackTrace stack) {
    if (_closed) return;
    if (!_ready.isCompleted) {
      _ready.completeError(error, stack);
    } else {
      _events.addError(error, stack);
    }
    unawaited(close());
  }

  Future<void> close() => _closing ??= _shutdown();

  Future<void> _shutdown() async {
    _closed = true;
    _timeout?.cancel();
    if (_subscription != null && !_ready.isCompleted) {
      _ready.completeError(PartyFailure.disconnected);
    }
    unawaited(_events.close());
    try {
      await _subscription?.cancel();
    } on Exception {
      // The transport can close before cancellation completes.
    }
    try {
      await _socket.sink.close();
    } on Exception {
      // A broken transport can already have been closed by the platform.
    }
  }
}

PartyState decodePartyState(Object? data) {
  if (data
      case {
        'seq': final int sequence,
        'at': final int at,
        'position': final num position,
        'rate': final num rate,
        'phase': final String phase,
        'episode': final Map<String, Object?> episode,
      }
      when sequence >= 0 &&
          at >= 0 &&
          position >= 0 &&
          position.isFinite &&
          position <= 0x1FFFFFFFFFFFFF / Duration.microsecondsPerSecond &&
          rate > 0 &&
          rate.isFinite &&
          rate <= 100) {
    final id = episode['id'];
    final kind = PartyPhase.values
        .where((item) => item.name == phase)
        .firstOrNull;
    if (id is! String ||
        !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id) ||
        kind == null) {
      throw const FormatException('Invalid room episode');
    }
    final title = switch (episode['release']) {
      {'name': final String name} => name,
      _ => '',
    };
    return PartyState(
      sequence: sequence,
      atMillis: at,
      phase: kind,
      episodeId: id,
      position: Duration(milliseconds: (position * 1000).round()),
      rate: rate.toDouble(),
      title: title,
    );
  }
  throw const FormatException('Invalid room state');
}
