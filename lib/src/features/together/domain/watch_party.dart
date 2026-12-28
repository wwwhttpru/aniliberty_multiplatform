/// The official join form accepts Crockford-style equivalents for 0 and 1.
String? roomCode(String input) {
  final code = input
      .toUpperCase()
      .replaceAll(RegExp(r'[\s-]'), '')
      .replaceAll('O', '0')
      .replaceAll(RegExp('[IL]'), '1');
  return RegExp(r'^[0-9A-HJKMNP-TV-Z]{5}$').hasMatch(code) ? code : null;
}

enum PartyPhase { starting, playing, paused, browsing }

final class PartyState {
  final int sequence;
  final int atMillis;
  final String episodeId;
  final String title;
  final Duration position;
  final double rate;
  final PartyPhase phase;

  const PartyState({
    required this.sequence,
    required this.atMillis,
    required this.episodeId,
    required this.position,
    required this.rate,
    required this.phase,
    this.title = '',
  });

  Duration positionAt(int serverMillis, Duration duration) {
    final elapsed = serverMillis - atMillis;
    final delta = phase == PartyPhase.playing && elapsed > 0
        ? Duration(milliseconds: (elapsed * rate).round())
        : Duration.zero;
    final next = position + delta;
    return duration > Duration.zero && next > duration ? duration : next;
  }
}

final class Invitation {
  final String code;
  final PartyState state;
  final String host;
  final int? count;
  const Invitation({
    required this.code,
    required this.state,
    this.host = '',
    this.count,
  });
}

sealed class PartyEvent {
  const PartyEvent();
}

final class PartyUpdated extends PartyEvent {
  final PartyState state;
  const PartyUpdated(this.state);
}

final class PartyMembers extends PartyEvent {
  final Map<String, String> names;
  const PartyMembers(this.names);
}

final class PartyEnded extends PartyEvent {
  const PartyEnded();
}

abstract interface class PartyConnection {
  Stream<PartyEvent> get events;
  Future<void> publish(PartyState state);
  Future<void> close({bool endRoom = false});
}

typedef PartySession = ({
  Invitation room,
  PartyConnection connection,
  int clockOffset,
});

abstract interface class WatchPartyRepository {
  Future<Invitation> preview(String code);
  Future<PartySession> create(String episodeId);
  Future<PartySession> join(String code);
}

enum PartyFailure implements Exception {
  missing('Комната закрыта или код неверен'),
  denied('Доступ к комнате ограничен'),
  full('В комнате нет свободных мест'),
  busy('Слишком много попыток. Попробуйте позже'),
  roomBusy('Комната временно занята. Попробуйте позже'),
  outdated('Состояние комнаты уже изменилось'),
  unavailable('Сервер совместного просмотра не отвечает'),
  disconnected('Связь с комнатой потеряна');

  final String message;
  const PartyFailure(this.message);
}
