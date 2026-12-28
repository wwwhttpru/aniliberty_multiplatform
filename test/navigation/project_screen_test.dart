import 'package:aniliberty_multiplatform/src/features/more/router/more_route.dart';
import 'package:aniliberty_multiplatform/src/features/more/widget/component/project_section.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const destinations = {
    ProjectPage.support: 'Patreon · из других стран',
    ProjectPage.apps: 'Новости AniLibrix',
    ProjectPage.rules: 'Полные правила',
  };

  for (final entry in destinations.entries) {
    testWidgets('project ${entry.key.name} is readable on a narrow phone', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.5),
            ),
            child: ProjectScreen(page: entry.key),
          ),
        ),
      );
      expect(find.text(entry.key.title), findsOneWidget);
      await tester.scrollUntilVisible(find.text(entry.value), 300);
      await tester.pumpAndSettle();
      expect(find.text(entry.value).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
