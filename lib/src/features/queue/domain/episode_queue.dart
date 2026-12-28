import 'dart:convert';

import 'package:aniliberty_multiplatform/src/core/database/base/key_value_db.dart';
import 'package:flutter/foundation.dart';

/// Metadata only. Current stream URLs and access restrictions are always
/// resolved by the player when it opens an episode.
@immutable
final class QueuedEpisode {
  final String id;
  final String releaseName;
  final String number;
  final String? name;
  final int duration;
  final String? preview;

  const QueuedEpisode({
    required this.id,
    required this.releaseName,
    required this.number,
    this.name,
    this.duration = 0,
    this.preview,
  });

  static bool validId(String id) => RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id);

  Map<String, Object?> toJson() => {
    'id': id,
    'release': releaseName,
    'number': number,
    'name': name,
    'duration': duration,
    'preview': preview,
  };

  static QueuedEpisode? parse(Object? item) {
    if (item
        case {
          'id': final String id,
          'release': final String release,
          'number': final String number,
          'name': final String? name,
          'duration': final int duration,
          'preview': final String? preview,
        }
        when validId(id)) {
      return QueuedEpisode(
        id: id,
        releaseName: release,
        number: number,
        name: name,
        duration: duration,
        preview: preview,
      );
    }
    return null;
  }
}

/// One device-local list shared by the release menus, queue and player.
/// Changes are visible immediately, with serialized writes and retry support.
final class EpisodeQueue extends ChangeNotifier {
  final IKeyValueDB<String> _storage;
  List<QueuedEpisode> _items = const [];
  Future<void> _pending = Future<void>.value();
  bool _readFailed = false;
  bool _writeFailed = false;
  bool _loading = false;

  EpisodeQueue(this._storage);

  List<QueuedEpisode> get items => _items;
  bool get available => !_loading && !_readFailed;
  bool get writeFailed => _writeFailed;
  bool get loading => _loading;
  bool contains(String id) => _items.any((item) => item.id == id);

  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    notifyListeners();
    try {
      final raw = await _storage.read();
      final Object? data = raw == null ? const [] : jsonDecode(raw);
      if (data is! List<Object?>) throw const FormatException('Invalid queue');
      final ids = <String>{};
      _items = List.unmodifiable(
        data
            .map(QueuedEpisode.parse)
            .whereType<QueuedEpisode>()
            .where((entry) => ids.add(entry.id)),
      );
      _readFailed = false;
    } on FormatException {
      _items = const [];
      _readFailed = false;
    } on Exception {
      _readFailed = true;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void add(QueuedEpisode item) {
    if (!available || !QueuedEpisode.validId(item.id) || contains(item.id)) {
      return;
    }
    _replace([..._items, item]);
  }

  void remove(String id) {
    if (available && contains(id)) {
      _replace(_items.where((item) => item.id != id));
    }
  }

  /// Both indices refer to the final visual order.
  void move(int from, int to) {
    if (!available ||
        from == to ||
        from < 0 ||
        from >= _items.length ||
        to < 0 ||
        to >= _items.length) {
      return;
    }
    final next = _items.toList();
    final moved = next.removeAt(from);
    next.insert(to, moved);
    _replace(next);
  }

  void _replace(Iterable<QueuedEpisode> items) {
    _items = List.unmodifiable(items);
    save();
    notifyListeners();
  }

  void save() {
    final snapshot = _items;
    _pending = _pending.then((_) async {
      if (!identical(snapshot, _items)) return;
      var failed = false;
      try {
        await _storage.createOrUpdate(jsonEncode(snapshot));
      } on Exception {
        failed = true;
      }
      if (_writeFailed != failed && identical(snapshot, _items)) {
        _writeFailed = failed;
        notifyListeners();
      }
    });
  }

  Future<void> close() async {
    await _pending;
    dispose();
  }
}
