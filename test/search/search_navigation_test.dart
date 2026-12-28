import 'package:aniliberty_multiplatform/src/features/search/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/search/widget/widget.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/discovery_host.dart';

void main() {
  testWidgets('slash launches search outside editable text only', (
    tester,
  ) async {
    var count = 0;
    await tester.pumpWidget(
      CallbackShortcuts(
        bindings: {const SearchActivator(): () => count++},
        child: const MaterialApp(home: Scaffold(body: TextField())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.slash);
    expect(count, 1);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.slash);
    expect(count, 1);
  });

  testWidgets('links offer explicit navigation and stay out of title search', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final scope = _Scope();
    await tester.pumpWidget(
      discoveryHost<SearchContainerOutputScope>(
        scope,
        const SearchReleaseTextField(),
      ),
    );
    await tester.enterText(find.byType(TextField), 'One Piece');
    await tester.enterText(
      find.byType(TextField),
      'https://aniliberty.top/anime/releases/one-piece?token=private',
    );
    await tester.pump();
    expect(scope.animeSearchWM.queries, ['One Piece', '']);
    expect(find.byTooltip('Открыть ссылку'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField),
      'www.aniliberty.top/auth/registration',
    );
    await tester.pump();
    expect(find.byTooltip('Открыть на сайте'), findsOneWidget);
    expect(scope.animeSearchWM.queries.lastOrNull, isEmpty);
    await tester.enterText(
      find.byType(TextField),
      'https://other.example/anime/catalog',
    );
    await tester.pump();
    expect(find.text('Ссылка не поддерживается'), findsOneWidget);
    expect(find.byTooltip('Открыть ссылку'), findsNothing);
    expect(scope.animeSearchWM.queries.lastOrNull, isEmpty);
  });
}

class _Scope extends Fake implements SearchContainerOutputScope {
  @override
  final _Model animeSearchWM = _Model();
}

class _Model extends Fake implements IAnimeSearchWM {
  final queries = <String>[];
  @override
  String get query => '';
  @override
  void search(String value) => queries.add(value);
}
