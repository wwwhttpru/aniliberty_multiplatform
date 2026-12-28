import 'package:aniliberty_multiplatform/src/features/feed/widget/home_shortcuts.dart';
import 'package:aniliberty_multiplatform/src/features/settings/data/quick_actions_setting.dart';
import 'package:aniliberty_multiplatform/src/features/settings/domain/entity/quick_action.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'account_fixture.dart';

void main() {
  test(
    'shortcuts distinguish new installs and intentionally empty sets',
    () async {
      final db = MemoryStorage();
      final settings = QuickActionsSetting(db);
      expect(await settings.read(), QuickAction.defaults);
      await settings.createOrUpdate({});
      expect(await settings.read(), isEmpty);
      db.value = 'history,removed,history';
      expect(await settings.read(), {QuickAction.history});
    },
  );

  for (final width in [320.0, 600.0, 1280.0]) {
    testWidgets('shortcuts remain reachable at width $width', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = Size(width, 600);
      addTearDown(tester.view.reset);
      final selected = <QuickAction>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              title: const Text('Главная'),
              actions: [
                ShortcutButtons(
                  enabled: QuickAction.values.toSet(),
                  loading: false,
                  onSelected: selected.add,
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.byTooltip('Поиск'), findsNothing);
      await tester.tap(find.byTooltip('Случайный релиз'));
      if (width < 520) {
        await tester.tap(find.byTooltip('Быстрые действия'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('История просмотра'));
      } else {
        await tester.tap(find.byTooltip('История просмотра'));
      }
      await tester.pumpAndSettle();
      expect(selected, [QuickAction.random, QuickAction.history]);
      expect(tester.takeException(), isNull);
    });
  }
}
