import 'package:fisher_core/fisher_core.dart';
import 'package:fisher_fuzzy_flutter/main.dart';
import 'package:fisher_fuzzy_flutter/ui/membership_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('assigned values are used in operations on the same tab',
      (tester) async {
    await tester.pumpWidget(const FisherFuzzyApp());
    expect(find.byType(Tab), findsNWidgets(2));
    expect(find.byType(NavigationBar), findsNothing);

    await tester.enterText(find.widgetWithText(TextField, 'Масштаб'), '3');
    await tester.tap(find.text('Присвоить величину'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Сравнить'));
    await tester.tap(find.text('Сравнить'));
    await tester.pumpAndSettle();
    expect(find.textContaining('A > B по центроиду'), findsOneWidget);

    await tester.ensureVisible(find.text('Вычислить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Вычислить'));
    await tester.pumpAndSettle();
    expect(find.text('Результат: A + B'), findsOneWidget);
  });

  testWidgets('manual input joins the generated set and is clustered',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 780);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const FisherFuzzyApp());

    await tester.tap(find.text('Набор и кластеры'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сгенерировать набор'));
    await tester.pumpAndSettle();
    expect(find.text('Величин в наборе: 150'), findsOneWidget);

    await tester.tap(find.text('Величины и операции'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Масштаб'), '2.75');
    await tester.tap(find.text('Добавить в набор'));
    await tester.pumpAndSettle();
    expect(find.text('Величина M001 добавлена в набор.'), findsOneWidget);

    await tester.tap(find.text('Набор и кластеры'));
    await tester.pumpAndSettle();
    expect(find.text('Величин в наборе: 151'), findsOneWidget);

    final criterion = find.byType(DropdownButton<FuzzyClusterCriterion>);
    await tester.ensureVisible(criterion);
    await tester.tap(criterion);
    await tester.pumpAndSettle();
    await tester.tap(find.text('По центроиду').last);
    await tester.pumpAndSettle();

    final count = find.widgetWithText(TextField, 'Количество кластеров');
    await tester.ensureVisible(count);
    await tester.enterText(count, '4');
    final run = find.text('Выполнить кластеризацию');
    await tester.ensureVisible(run);
    await tester.pumpAndSettle();
    await tester.tap(run);
    await tester.pumpAndSettle();

    expect(find.text('Кластеров: 4'), findsOneWidget);
    final membershipChart =
        find.byKey(const ValueKey('cluster-membership-chart'));
    final allCurves = tester.widget<MembershipChart>(membershipChart).curves;
    expect(allCurves.length, 151);
    expect(allCurves.map((curve) => curve.color).toSet().length, 4);

    final selector = find.byType(DropdownButton<int>);
    await tester.ensureVisible(selector);
    await tester.pumpAndSettle();
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Кластер 1').last);
    await tester.pumpAndSettle();
    final selectedCurves =
        tester.widget<MembershipChart>(membershipChart).curves;
    expect(selectedCurves.length, inInclusiveRange(1, 148));
    expect(selectedCurves.map((curve) => curve.color).toSet().length, 1);
    final chart = find.byKey(const ValueKey('cluster-chart'));
    await tester.ensureVisible(chart);
    await tester.pumpAndSettle();
    expect(tester.widget<Semantics>(chart).properties.label,
        'Диаграмма кластеров по центроидам');

    final members = find.text('Состав кластеров');
    await tester.ensureVisible(members);
    await tester.pumpAndSettle();
    await tester.tap(members);
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp(r'^Кластер \d+ \(\d+\): .*M001')),
        findsOneWidget);
  });

  testWidgets('generated table reopens and filters alpha-cut widths',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 780);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const FisherFuzzyApp());

    await tester.tap(find.text('Набор и кластеры'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сгенерировать набор'));
    await tester.pumpAndSettle();

    final summary = find.text('Величин в наборе: 150');
    await tester.tap(summary);
    await tester.pumpAndSettle();
    final table = find.byType(DataTable);
    expect(tester.widget<DataTable>(table).rows.length, 150);

    final scroller =
        find.byKey(const PageStorageKey<String>('number-table-scroll'));
    await tester.ensureVisible(find.text('Величина'));
    await tester.pumpAndSettle();
    await tester.dragFrom(tester.getTopLeft(scroller) + const Offset(100, 20),
        const Offset(-160, 0));
    await tester.pumpAndSettle();

    await tester.ensureVisible(summary);
    await tester.pumpAndSettle();
    await tester.tap(summary);
    await tester.pumpAndSettle();
    await tester.tap(summary);
    await tester.pumpAndSettle();
    expect(tester.widget<DataTable>(table).rows.length, 150);

    final percent = find.widgetWithText(TextField, '% от максимума');
    final apply = find.text('Применить фильтр');
    await tester.ensureVisible(percent);
    await tester.pumpAndSettle();
    await tester.enterText(percent, '100');
    await tester.ensureVisible(apply);
    await tester.pumpAndSettle();
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(find.text('Найдено: 0 из 150'), findsOneWidget);
    expect(table, findsNothing);

    await tester.ensureVisible(percent);
    await tester.pumpAndSettle();
    await tester.enterText(percent, '0');
    await tester.ensureVisible(apply);
    await tester.pumpAndSettle();
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(find.text('Найдено: 150 из 150'), findsOneWidget);
    expect(tester.widget<DataTable>(table).columns.length, 6);
  });
}
