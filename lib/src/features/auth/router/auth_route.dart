import 'package:meta/meta.dart';
import 'package:yx_navigation/yx_navigation.dart';

/// Route configuration for authentication screens.
///
/// Provides route definitions and utilities for navigating to authentication
/// screens such as login.
@immutable
class AuthRoute {
  /// Login screen ID
  YxRoute get login => const YxRoute(id: 'login');

  /// Login is available inside this route, so it remains after sign-in.
  YxRoute get linkDevice => const YxRoute(id: 'link-device');

  YxRoute get verifyEmail => const YxRoute(id: 'verify-email');

  /// Password recovery can also start inside a signed-in profile.
  Set<YxRoute> get guestOnlyRoutes => {login, verifyEmail};

  /// Forget password screen ID
  YxRoute get forgetPassword => const YxRoute(id: 'forgetPassword');

  /// Reset password screen ID
  YxRoute get resetPassword => const YxRoute(id: 'resetPassword');

  /// Screens in the same authentication flow replace one another.
  Set<YxRoute> get unauthenticatedRoutes => {
    ...guestOnlyRoutes,
    forgetPassword,
    resetPassword,
  };

  const AuthRoute();
}
