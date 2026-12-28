import 'dart:async';

import 'package:flutter/foundation.dart';

/// One bulk endpoint per signed-in screen. Cards only look up their own ID.
/// A refresh cannot overwrite a pending write, even if its card scrolls away.
final class LibraryMembership<T extends Object> extends ChangeNotifier {
  final Future<Map<int, T>> Function() _read;
  final Future<void> Function(int id, T? value) _write;
  final _pending = <int>{};
  Map<int, T>? _items;
  bool _loading = false;
  bool _refreshQueued = false;
  bool _disposed = false;

  LibraryMembership({required this._read, required this._write});

  bool get needsRetry => !_loading && _items == null;
  bool isBusy(int id) => _loading || _pending.contains(id);
  T? value(int id) => _items?[id];

  Future<void> refresh() async {
    if (_disposed) return;
    if (_loading || _pending.isNotEmpty) {
      _refreshQueued = true;
      return;
    }
    _loading = true;
    notifyListeners();
    try {
      final result = await _read();
      if (!_disposed) _items = Map.of(result);
    } on Exception {
      // The action becomes a retry button, independently of other endpoints.
      _items = null;
    } finally {
      _loading = false;
      _finish();
    }
  }

  Future<void> set(int id, T? value) async {
    final items = _items;
    if (_disposed || items == null || isBusy(id) || items[id] == value) return;
    _pending.add(id);
    notifyListeners();
    try {
      await _write(id, value);
      if (_disposed) return;
      if (value == null) {
        items.remove(id);
      } else {
        items[id] = value;
      }
    } finally {
      _pending.remove(id);
      _finish();
    }
  }

  void _finish() {
    if (_disposed) return;
    if (_refreshQueued && _pending.isEmpty) {
      _refreshQueued = false;
      unawaited(refresh());
    } else {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _items = null;
    super.dispose();
  }
}
