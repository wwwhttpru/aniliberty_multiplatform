import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'discovery_host.dart';

void main() {
  testWidgets(
    'the sheet rejects invalid input and applies the corrected range',
    (tester) async {
      final scope = _Scope();
      addTearDown(scope.catalogReferencesSM.close);
      addTearDown(scope.catalogFilterSM.close);
      await tester.pumpWidget(
        discoveryHost<CatalogContainerOutputScope>(
          scope,
          const CatalogFilterSheet(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byType(FilterSliderItem),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(find.byType(TextField).first, '1800');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Применить'));
      await tester.pumpAndSettle();
      expect(scope.navigation.closed, isFalse);
      expect(scope.catalogFilterSM.state.filter.year, isNull);
      await tester.enterText(find.byType(TextField).first, '2021');
      await tester.enterText(find.byType(TextField).last, '2015');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Применить'));
      await tester.pumpAndSettle();
      expect(scope.navigation.closed, isTrue);
      expect(
        scope.catalogFilterSM.state.filter.year,
        const ReferencesYearsValue(fromYear: 2015, toYear: 2021),
      );
    },
  );

  test('reference years can be unordered, descending, or a single year', () {
    ReferencesYearsValue bounds(List<int> years) =>
        ReferencesYearsValue.fromYears(ReferencesYearsModel(years: years));

    expect(
      bounds([2020, 1996, 2025, 2001]),
      const ReferencesYearsValue(fromYear: 1996, toYear: 2025),
    );
    expect(bounds([2025, 1996]), bounds([1996, 2025]));
    expect(
      bounds([2025]),
      const ReferencesYearsValue(fromYear: 2025, toYear: 2025),
    );
    expect(
      bounds([]),
      ReferencesYearsValue(fromYear: 1990, toYear: DateTime.now().year),
    );
  });

  testWidgets(
    'a single reference year disables editing without invalid divisions',
    (tester) async {
      await tester.pumpWidget(_host([], min: 2023, max: 2023));
      final slider = tester.widget<RangeSlider>(find.byType(RangeSlider));
      expect(slider.values, const RangeValues(2023, 2023));
      expect(slider.onChanged, isNull);
      expect(slider.divisions, isNull);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(_fields(tester), ['2023', '2023']);
    },
  );

  testWidgets('reversed input is sent in order and normalized on Done', (
    tester,
  ) async {
    final changes = <(int, int)>[];
    await tester.pumpWidget(_host(changes));
    await tester.enterText(find.byType(TextField).first, '2017');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, '2004');
    await tester.pump();
    expect(changes.lastOrNull, (2004, 2017));
    expect(_fields(tester), ['2017', '2004']);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(_fields(tester), ['2004', '2017']);
    expect(
      tester.widget<RangeSlider>(find.byType(RangeSlider)).values,
      const RangeValues(2004, 2017),
    );
  });

  testWidgets(
    'invalid years block submission and a quick choice clears the errors',
    (tester) async {
      final changes = <(int, int)>[];
      await tester.pumpWidget(_host(changes, min: 2003, max: 2023));
      final form = tester.state<FormState>(find.byType(Form));
      await tester.enterText(find.byType(TextField).first, '2002');
      await tester.enterText(find.byType(TextField).last, '2024');
      await tester.pumpAndSettle();
      expect(form.validate(), isFalse);
      expect(changes, isEmpty);
      expect(find.text('До 2000'), findsNothing);
      await tester.tap(find.text('2020–2023'));
      await tester.pumpAndSettle();
      expect(form.validate(), isTrue);
      expect(changes.single, (2020, 2023));
      expect(_fields(tester), ['2020', '2023']);
    },
  );

  testWidgets(
    'all website periods update both inputs and slider on narrow screens',
    (tester) async {
      final changes = <(int, int)>[];
      final year = DateTime.now().year;
      await tester.pumpWidget(_host(changes, max: year + 1));
      for (final (label, start, end) in [
        ('$year', year, year),
        ('${year - 1}', year - 1, year - 1),
        ('2020–2024', 2020, 2024),
        ('2010–2019', 2010, 2019),
        ('2000–2009', 2000, 2009),
        ('До 2000', 1991, 1999),
      ]) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(changes.lastOrNull, (start, end));
        expect(_fields(tester), ['$start', '$end']);
        final slider = tester.widget<RangeSlider>(find.byType(RangeSlider));
        expect(slider.values, RangeValues(start.toDouble(), end.toDouble()));
      }
    },
  );

  testWidgets(
    'restoring a route updates the years without submitting a new filter',
    (tester) async {
      final changes = <(int, int)>[];
      await tester.pumpWidget(_host(changes, from: 2020, to: 2021));
      await tester.pumpWidget(_host(changes, from: 1980, to: 2005));
      await tester.pumpAndSettle();
      expect(_fields(tester), ['1991', '2005']);
      expect(changes, isEmpty);
    },
  );

  testWidgets(
    'the slider restores the full interval and updates the input fields',
    (tester) async {
      final changes = <(int, int)>[];
      await tester.pumpWidget(
        _host(changes, min: 2027, max: 1991, from: 2020, to: 2011),
      );
      expect(_fields(tester), ['2011', '2020']);
      final slider = tester.widget<RangeSlider>(find.byType(RangeSlider));
      const full = RangeValues(1991, 2027);
      slider.onChanged?.call(full);
      await tester.pump();
      expect(changes, isEmpty);
      expect(_fields(tester), ['1991', '2027']);
      slider.onChangeEnd?.call(full);
      await tester.pumpAndSettle();
      expect(changes.single, (1991, 2027));
    },
  );
}

class _Scope extends Fake implements CatalogContainerOutputScope {
  final navigation = _Navigation();
  @override
  final catalogFilterSM = CatalogFilterSM();
  @override
  final catalogReferencesSM = CatalogReferencesSM(repository: _Repository());
  @override
  late final catalogFilterWM = CatalogFilterWM(
    catalogFilterSM: catalogFilterSM,
    catalogReferencesSM: catalogReferencesSM,
    catalogNavigationInteractor: navigation,
  );
}

class _Navigation extends Fake implements ICatalogNavigationInteractor {
  bool closed = false;
  @override
  void closeFilter() => closed = true;
}

class _Repository extends Fake implements ICatalogRepository {
  @override
  Future<AnimeCatalogReferencesModel> readReferencesFromNetwork() async =>
      const AnimeCatalogReferencesModel(
        ageRatings: ReferencesAgeRatingsModel(ageRatings: []),
        genres: ReferencesGenresModel(genres: []),
        productionStatuses: ReferencesProductionStatusesModel(
          productionStatuses: [],
        ),
        publishStatuses: ReferencesPublishStatusesModel(publishStatuses: []),
        seasons: ReferencesSeasonsModel(seasons: []),
        sorting: ReferencesSortingModel(sorting: []),
        types: ReferencesTypesModel(types: []),
        years: ReferencesYearsValue(fromYear: 1991, toYear: 2027),
      );
}

List<String?> _fields(WidgetTester tester) => tester
    .widgetList<TextField>(find.byType(TextField))
    .map((field) => field.controller?.text)
    .toList();

Widget _host(
  List<(int, int)> changes, {
  int min = 1991,
  int max = 2027,
  int? from,
  int? to,
}) {
  var selected = (from, to);
  return MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 296,
        child: Form(
          child: StatefulBuilder(
            builder: (context, setState) => FilterSliderItem(
              min: min,
              max: max,
              minCurrent: selected.$1,
              maxCurrent: selected.$2,
              onChange: (start, end) {
                changes.add((start, end));
                setState(() => selected = (start, end));
              },
            ),
          ),
        ),
      ),
    ),
  );
}
