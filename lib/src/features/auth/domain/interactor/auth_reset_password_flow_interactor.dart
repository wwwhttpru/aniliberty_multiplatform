import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/auth/domain/interactor/auth_navigation_interactor.dart';
import 'package:aniliberty_multiplatform/src/features/auth/domain/repository/auth_repository.dart';
import 'package:aniliberty_multiplatform/src/features/auth/domain/state/reset_password_state.dart';
import 'package:aniliberty_multiplatform/src/features/auth/domain/state_manager/reset_password_sm.dart';
import 'package:meta/meta.dart';
import 'package:rxdart/rxdart.dart';

/// {@template auth_reset_password_flow_interactor}
/// Interactor for handling reset password flow
///
/// Guests proceed to login. Signed-in users return to their previous page.
/// {@endtemplate}
class AuthResetPasswordFlowInteractor {
  /// {@macro reset_password_sm}
  final ResetPasswordSM _resetPasswordSM;

  /// {@macro auth_navigation_interactor}
  final IAuthNavigationInteractor _navigationInteractor;
  final IAuthRepository _repository;

  /// Subscription to reset password state changes
  StreamSubscription<ResetPasswordState>? _onResetPasswordStateSub;

  /// {@macro auth_reset_password_flow_interactor}
  AuthResetPasswordFlowInteractor({
    required this._resetPasswordSM,
    required this._navigationInteractor,
    required this._repository,
  });

  /// Initialize the interactor
  ///
  /// Starts listening to reset password state changes.
  @mustCallSuper
  Future<void> init() async {
    assert(
      _onResetPasswordStateSub == null,
      'onResetPasswordStateSub must be null',
    );

    _onResetPasswordStateSub = _resetPasswordSM.stream
        .startWith(_resetPasswordSM.state)
        .distinct()
        .listen(_onResetPasswordState);
  }

  /// Close the interactor
  ///
  /// Cancels the subscription to reset password state changes.
  @mustCallSuper
  Future<void> dispose() async {
    assert(
      _onResetPasswordStateSub != null,
      'onResetPasswordStateSub must not be null',
    );

    await _onResetPasswordStateSub?.cancel();
    _onResetPasswordStateSub = null;
  }

  Future<void> _onResetPasswordState(ResetPasswordState state) async {
    if (!state.isSuccess) {
      return;
    }

    final active = _onResetPasswordStateSub;
    if (active == null) return;
    var offerLogin = false;
    try {
      offerLogin = !await _repository.readIsAuthenticated();
    } on Exception {
      // The reset succeeded. Never invite an account switch on a storage error.
    }
    if (!identical(active, _onResetPasswordStateSub)) return;
    if (offerLogin) {
      _navigationInteractor.openLogin();
    } else {
      _navigationInteractor.closeResetPassword();
    }
  }
}
