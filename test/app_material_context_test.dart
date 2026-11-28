import 'package:aniliberty_multiplatform/src/features/app/widget/success_app/app_material_context.dart';
import 'package:aniliberty_multiplatform/src/features/settings/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_navigation/yx_navigation.dart';
import 'package:yx_navigation_flutter/yx_navigation_flutter.dart';

void main() {
  testWidgets('yx pages use the standalone Material route', (tester) async {
    final screen = await _pumpApp(tester, language: AppLanguage.en);

    expect(ModalRoute.of(screen)?.settings, isA<MaterialPage<Object?>>());
    expect(Theme.of(screen).brightness, Brightness.dark);
  });

  testWidgets('the selected Russian locale reaches Material widgets', (
    tester,
  ) async {
    final screen = await _pumpApp(tester, language: AppLanguage.ru);

    expect(Localizations.localeOf(screen), const Locale('ru'));
    expect(MaterialLocalizations.of(screen), isA<MaterialLocalizationRu>());
  });
}

Future<BuildContext> _pumpApp(
  WidgetTester tester, {
  required AppLanguage language,
}) async {
  const route = YxRoute(id: 'screen');
  const screenKey = ValueKey('screen');
  final stateManager = RouteNodeStateManager(
    routeNode: RouteNode.fromRoute(
      route: const YxRoute(id: 'root'),
      children: [route.toNode()],
    ),
  );
  final resolver = RouteDeclarationResolver(
    declarations: [
      RouteBuilderDeclaration(
        route: route,
        routeBuilder: RouteBuilder.widget(
          builder: (context, routeNode) => const Scaffold(key: screenKey),
        ),
      ),
    ],
  );
  final delegate = YxRouterDelegate(
    stateManager: stateManager,
    routeNodeBuilder: BaseRouteNodeBuilder(routeDeclarationResolver: resolver),
  );
  addTearDown(() async {
    await delegate.dispose();
    await stateManager.close();
  });

  await tester.pumpWidget(
    AppMaterialContext(
      routerConfig: RouterConfig<RouteNode>(
        routerDelegate: delegate,
        backButtonDispatcher: RootBackButtonDispatcher(),
      ),
      language: language,
      themeMode: AppThemeMode.dark,
    ),
  );
  await tester.pumpAndSettle();

  return tester.element(find.byKey(screenKey));
}
