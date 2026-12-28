import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/app/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_scope/yx_scope.dart';
import 'package:yx_scope_flutter/yx_scope_flutter.dart';

/// Supplies the app configuration required by poster widgets without services.
Widget discoveryHost<T>(T scope, Widget child) => MaterialApp(
  home: AdaptiveScope(
    child: ScopeProvider<AppContainerOutputScope>(
      holder: ScopeStateHolder(ScopeState.available(scope: _AppScope())),
      child: ScopeProvider<T>(
        holder: ScopeStateHolder(ScopeState.available(scope: scope)),
        child: Scaffold(body: child),
      ),
    ),
  ),
);

class _AppScope extends Fake implements AppContainerOutputScope {
  @override
  AppConfig get appConfig => const AppConfigImpl(urlConfig: AppUrlConfigImpl());
}
