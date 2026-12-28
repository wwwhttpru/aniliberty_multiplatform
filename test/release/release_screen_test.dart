import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/app/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_scope/yx_scope.dart';
import 'package:yx_scope_flutter/yx_scope_flutter.dart';

import '../catalog/release_fixture.dart';

void main() {
  for (final width in [320.0, 600.0, 1280.0]) {
    testWidgets('guest release page at $width logical pixels', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        ScopeProvider<AppContainerOutputScope>(
          holder: ScopeStateHolder(ScopeStateAvailable(scope: _App())),
          child: ScopeProvider<AuthContainerOutputScope>(
            holder: ScopeStateHolder(ScopeStateAvailable(scope: _Auth())),
            child: ScopeProvider<ReleaseContainerOutputScope>(
              holder: ScopeStateHolder(ScopeStateAvailable(scope: _Release())),
              child: const MaterialApp(
                home: AdaptiveScope(child: ReleaseScreen()),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Forest'), findsOneWidget);
      await tester.ensureVisible(find.text('Эпизоды'));
      await tester.pumpAndSettle();
      expect(find.text('Выходит по мере готовности'), findsOneWidget);
      expect(find.text('Эпизод 1'), findsOneWidget);
      await tester.ensureVisible(find.text('Работа над релизом'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Работа над релизом'));
      await tester.pumpAndSettle();
      expect(find.text('Нет участников'), findsOneWidget);
    });
  }

  test('release route rejects malformed aliases', () {
    const route = ReleaseRoute();
    for (final alias in [' ', '.', '..']) {
      expect(
        route.getAliasOrIDFromMap({route.releaseAliasOrId: alias}),
        isNull,
      );
    }
  });
}

class _App extends Fake implements AppContainerOutputScope {
  @override
  AppConfig get appConfig => const AppConfigImpl(urlConfig: AppUrlConfigImpl());
}

class _Auth extends Fake implements AuthContainerOutputScope {
  @override
  final authSM = _Guest();
}

class _Guest extends Fake implements AuthSM {
  @override
  AuthState get state => const AuthState.unauthenticated();

  @override
  Stream<AuthState> get stream => const Stream.empty();
}

class _Release extends Fake implements ReleaseContainerOutputScope {
  @override
  final releaseSM = _LoadedRelease();

  @override
  final releaseWM = _ReleaseActions();
}

class _LoadedRelease extends Fake implements ReleaseSM {
  @override
  ReleaseState get state => ReleaseState.success(
    release: discoveryRelease(7).copyWith(
      episodes: const [],
      episodesTotal: 2,
      notification: 'Выходит по мере готовности',
    ),
  );

  @override
  Stream<ReleaseState> get stream => const Stream.empty();
}

class _ReleaseActions extends Fake implements IReleaseWM {
  @override
  void read() {}
}
