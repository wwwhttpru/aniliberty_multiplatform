import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/app_status/app_status.dart';
import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';
import 'package:aniliberty_multiplatform/src/features/more/router/more_route.dart';
import 'package:aniliberty_multiplatform/src/features/settings/settings.dart';
import 'package:meta/meta.dart';
import 'package:yx_navigation/yx_navigation.dart';

/// {@template more_wm}
/// Widget model for the more screen
/// {@endtemplate}
abstract interface class IMoreWM {
  void openProfile();
  void openHistory();
  void openQueue();
  void openTogether();
  void openProject(ProjectPage page);
  void openLibrary(LibrarySection section);

  /// Open login screen
  void openLogin();

  /// Open help screen
  Uri get help;

  /// Open bug report screen
  Uri get bugReport;

  /// Open general settings screen
  void openGeneralSettings();

  /// Open video settings screen
  void openVideoSettings();

  /// Open app status screen
  void openAppStatus();
}

/// {@macro more_wm}
@immutable
class MoreWM implements IMoreWM {
  final MoreRoute _route;
  final NavigationController _controller;

  @override
  void openProfile() => _controller.push(_route.profile);
  @override
  void openProject(ProjectPage page) => _controller.push(_route.project(page));
  @override
  void openTogether() => _controller.push(_route.together);
  @override
  void openQueue() => _controller.push(_route.queue);
  @override
  void openHistory() => _controller.push(_route.history);
  @override
  void openLibrary(LibrarySection section) =>
      _controller.push(_route.library(section));

  /// Navigation controller for managing routes
  final IAuthNavigationInteractor _authNavigationInteractor;

  /// Settings navigation interactor
  final ISettingsNavigationInteractor _settingsNavigationInteractor;

  /// App status navigation interactor
  final IAppStatusNavigationInteractor _appStatusNavigationInteractor;

  /// App url config
  final AppUrlConfig _appUrlConfig;

  /// {@macro more_wm}
  const MoreWM({
    required this._route,
    required this._controller,
    required this._authNavigationInteractor,
    required this._settingsNavigationInteractor,
    required this._appStatusNavigationInteractor,
    required this._appUrlConfig,
  });

  @override
  void openLogin() => _authNavigationInteractor.openLogin();

  @override
  Uri get help => Uri.parse(_appUrlConfig.technicalSupport);

  @override
  Uri get bugReport => Uri.parse(_appUrlConfig.bugReport);

  @override
  void openGeneralSettings() =>
      _settingsNavigationInteractor.openGeneralSettings();

  @override
  void openVideoSettings() => _settingsNavigationInteractor.openVideoSettings();

  @override
  void openAppStatus() => _appStatusNavigationInteractor.openAppStatus();
}
