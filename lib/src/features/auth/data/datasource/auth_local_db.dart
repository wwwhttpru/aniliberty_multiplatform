import 'dart:async';

import 'package:aniliberty_multiplatform/src/core/database/database.dart';
import 'package:aniliberty_multiplatform/src/features/auth/data/model/auth_token.dart';

/// {@template i_auth_local_db}
/// Interface for local data source that stores user authentication token
/// {@endtemplate}
abstract interface class IAuthLocalDB {
  /// Opaque identity for rejecting delayed requests after an account change.
  Object get session;

  /// Cached after initialization. A null value means guest access.
  AuthToken? get currentToken;

  /// Stream of authorization token changes
  Stream<AuthToken?> get tokenStream;

  /// Create or update authorization token in local storage
  ///
  /// [token] - Authorization token to save
  Future<void> createOrUpdateToken(AuthToken token, {required Object session});

  /// Read authorization token from local storage
  ///
  /// Returns the saved token, or `null` if no token is stored
  Future<AuthToken?> readToken();

  /// Delete authorization token from local storage
  Future<void> deleteToken({required Object session});
}

/// {@macro i_auth_local_db}
///
/// Secure storage implementation of local storage for authentication token.
/// Uses flutter_secure_storage to persist data securely across app restarts.
final class AuthLocalDB implements IAuthLocalDB {
  /// Secure storage instance
  final IKeyValueDB<String> _keyValueDB;

  /// Controller for authorization token changes
  final _tokenController = StreamController<AuthToken?>.broadcast();

  /// Stream of authorization token changes
  @override
  Stream<AuthToken?> get tokenStream => _tokenController.stream;

  /// Authorization token cache
  AuthToken? _token;
  Object _session = Object();
  Future<void> _pending = Future<void>.value();
  bool _closed = false;

  @override
  Object get session => _session;

  @override
  AuthToken? get currentToken => _token;

  /// {@macro i_auth_local_db}
  AuthLocalDB({
    required this._keyValueDB,
  });

  /// Initializes the local data source and loads authentication state
  Future<void> init() async {
    AuthToken? token;
    try {
      token = await readToken();
    } finally {
      _setToken(token);
    }
  }

  /// Closes the local data source and disposes resources
  Future<void> dispose() async {
    _closed = true;
    await _pending;
    await _tokenController.close();
    _session = Object();
    _token = null;
  }

  @override
  Future<void> createOrUpdateToken(
    AuthToken token, {
    required Object session,
  }) => _change(session, token);

  // Check identity inside the queue so that only one concurrent login can win.
  Future<void> _change(Object expected, AuthToken? token) {
    final operation = _pending.then((_) async {
      if (_closed || !identical(expected, _session)) {
        throw const AuthSessionChanged();
      }
      if (token == null) {
        await _keyValueDB.delete();
      } else {
        if (token.token.isEmpty) {
          throw const FormatException('Missing authentication token');
        }
        await _keyValueDB.createOrUpdate(token.token);
      }
      _setToken(token);
    });
    // Return the original failure to its caller without cancelling later writes.
    _pending = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  @override
  Future<AuthToken?> readToken() async {
    if (_token != null) {
      return _token;
    }

    final value = await _keyValueDB.read();
    if (value == null) {
      return null;
    }
    final token = AuthToken(token: value);
    return token;
  }

  @override
  Future<void> deleteToken({required Object session}) => _change(session, null);

  void _setToken(AuthToken? token) {
    _session = Object();
    _token = token;
    _tokenController.add(_token);
  }
}

final class AuthSessionChanged implements Exception {
  const AuthSessionChanged();
}
