import 'package:fisher_fuzzy_flutter/main.dart';
import 'package:fisher_fuzzy_flutter/ui/membership_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('directly edited operands update plots and operations',
      (tester) async {
    await tester.pumpWidget(const FisherFuzzyApp());
    expect(find.byType(Tab), findsNWidgets(2));
    expect(find.byType(NavigationBar), findsNothing);

    expect(find.byType(MembershipChart), findsNWidgets(2));
    expect(find.byType(DropdownButton<int>), findsNothing);
    await tester.enterText(find.widgetWithText(TextField, 'k₁ (A)'), '12');
    await tester.pumpAndSettle();
    final chart =
        tester.widget<MembershipChart>(find.byType(MembershipChart).first);
    expect(chart.curves.single.number.k1, 12);
    await tester.ensureVisible(find.text('Сравнить'));
    await tester.tap(find.text('Сравнить'));
    await tester.pumpAndSettle();
    expect(find.textContaining('A > B по центроиду'), findsOneWidget);

    await tester.ensureVisible(find.text('Вычислить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Вычислить'));
    await tester.pumpAndSettle();
    expect(find.text('Результат: A + B'), findsOneWidget);
    final resultChart = find.byType(MembershipChart).last;
    expect(tester.widget<MembershipChart>(resultChart).xRange, isNotNull);
    final fullRange = find.text('Показать весь диапазон x');
    await tester.ensureVisible(fullRange);
    await tester.tap(fullRange);
    await tester.pumpAndSettle();
    expect(tester.widget<MembershipChart>(resultChart).xRange, isNull);

    final add = find.text('Добавить A в набор');
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Набор и кластеры'));
    await tester.pumpAndSettle();
    expect(find.text('Величин в наборе: 1'), findsOneWidget);
  });

  testWidgets('chart settings resize the plots without changing operands',
      (tester) async {
    await tester.pumpWidget(const FisherFuzzyApp());
    final charts = find.byType(MembershipChart);
    final original = tester.widget<MembershipChart>(charts.first);
    final originalHeight = tester.getSize(charts.first).height;

    await tester.tap(find.byTooltip('Настройки графиков'));
    await tester.pumpAndSettle();
    final slider = find.byType(Slider);
    await tester.tapAt(tester.getTopRight(slider) + const Offset(-10, 20));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Применить'));
    await tester.pumpAndSettle();

    final updated = tester.widget<MembershipChart>(charts.first);
    expect(updated.scale, greaterThan(1));
    expect(tester.getSize(charts.first).height, greaterThan(originalHeight));
    expect(updated.curves.single.number, same(original.curves.single.number));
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
    await tester.enterText(find.widgetWithText(TextField, 'k₁ (A)'), '12');
    await tester.tap(find.text('Добавить A в набор'));
    await tester.pumpAndSettle();
    expect(find.text('Величина 151 добавлена в набор.'), findsOneWidget);

    final addB = find.text('Добавить B в набор');
    await tester.ensureVisible(addB);
    await tester.pumpAndSettle();
    await tester.tap(addB);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Набор и кластеры'));
    await tester.pumpAndSettle();
    expect(find.text('Величин в наборе: 152'), findsOneWidget);

    expect(find.text('Критерий'), findsNothing);
    final alpha = find.widgetWithText(TextField, 'Уровень α₁');
    await tester.ensureVisible(alpha);
    await tester.enterText(alpha, '0,6');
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
        find.byKey(const ValueKey('dataset-membership-chart'));
    final allCurves = tester.widget<MembershipChart>(membershipChart).curves;
    expect(allCurves.length, 152);
    expect(
        allCurves.singleWhere((curve) => curve.number.label == '151').number.k1,
        12);
    expect(
        allCurves.singleWhere((curve) => curve.number.label == '152').number.k1,
        8);
    expect(allCurves.map((curve) => curve.color).toSet().length, 4);

    final firstStage = find.text('Этап 1 (α₁)');
    await tester.ensureVisible(firstStage);
    await tester.tap(firstStage);
    await tester.pumpAndSettle();
    final cut = tester.widget<MembershipChart>(membershipChart);
    expect(find.byType(MembershipChart), findsOneWidget);
    expect(cut.minimumMembership, 0.6);
    expect(cut.curves.map((curve) => curve.color),
        allCurves.map((curve) => curve.color));

    final secondStage = find.text('Этап 2 (α₂)');
    await tester.ensureVisible(secondStage);
    await tester.tap(secondStage);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Порог α₂'), '0');
    await tester.pumpAndSettle();
    expect(
        tester.widget<MembershipChart>(membershipChart).minimumMembership, 0.6);
    expect(tester.widget<MembershipChart>(membershipChart).curves.length, 152);

    final selector = find.byType(DropdownButton<int>);
    await tester.ensureVisible(selector);
    await tester.pumpAndSettle();
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Кластер 1').last);
    await tester.pumpAndSettle();
    final selected = tester.widget<MembershipChart>(membershipChart);
    final selectedCurves = selected.curves;
    expect(selected.minimumMembership, 0.6);
    expect(selectedCurves.length, inInclusiveRange(1, 149));
    expect(selectedCurves.map((curve) => curve.color).toSet().length, 1);
    expect(find.byKey(const ValueKey('cluster-chart')), findsNothing);

    final members = find.text('Состав кластеров');
    await tester.ensureVisible(members);
    await tester.pumpAndSettle();
    await tester.tap(members);
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp(r'^Кластер \d+ \(\d+\): .*\b151\b')),
        findsOneWidget);

    await tester.ensureVisible(alpha);
    await tester.enterText(alpha, '0,8');
    await tester.pumpAndSettle();
    expect(find.text('Кластеров: 4'), findsNothing);
    final updated = tester.widget<MembershipChart>(membershipChart);
    expect(updated.minimumMembership, 0.8);
    expect(updated.curves.every((curve) => curve.color == null), isTrue);
  });

  testWidgets(
      'the chart and table update immediately after each selection stage',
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
    final chart = find.byKey(const ValueKey('dataset-membership-chart'));
    expect(find.byType(MembershipChart), findsOneWidget);
    expect(tester.widget<MembershipChart>(chart).minimumMembership, isNull);
    await tester.ensureVisible(summary);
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

    Future<void> showStage(String label) async {
      final chip = find.text(label);
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.byType(MembershipChart), findsOneWidget);
    }

    await showStage('Этап 1 (α₁)');

    final alpha1 = find.widgetWithText(TextField, 'Уровень α₁');
    final alpha2 = find.widgetWithText(TextField, 'Порог α₂');
    double? cutoff() => tester.widget<MembershipChart>(chart).minimumMembership;
    List<MembershipCurve> curves() =>
        tester.widget<MembershipChart>(chart).curves;

    expect(cutoff(), 0.5);
    await showStage('Этап 2 (α₂)');
    expect(cutoff(), 0.5);
    await showStage('Этап 1 (α₁)');

    await tester.ensureVisible(alpha1);
    await tester.enterText(alpha1, '0,8');
    await tester.pumpAndSettle();
    expect(cutoff(), 0.8);
    final plot = find.descendant(of: chart, matching: find.byType(CustomPaint));
    final size = tester.getSize(plot);
    final bottom = size.height - 32;
    final cutY = bottom - (bottom - 14) * 0.8;
    expect(
        plot,
        paints
          ..clipRect(rect: Rect.fromLTRB(44, 10, size.width - 16 + 4, cutY)));

    await showStage('Этап 2 (α₂)');
    expect(cutoff(), 0.8);
    await showStage('Этап 1 (α₁)');
    final all = curves();
    final measurements = [
      for (final curve in all)
        (curve: curve, cut: curve.number.alphaCut(0.8).single),
    ];
    final products = [
      for (final item in measurements)
        (item.cut.end - item.cut.start) * (item.cut.start + item.cut.end) / 2,
    ];
    final pMax = products.reduce((a, b) => a > b ? a : b);
    final firstCut = measurements.first.cut;
    await showStage('Этап 2 (α₂)');
    expect(curves(), hasLength(products.where((p) => p / pMax > 0.75).length));
    expect(curves().map((curve) => curve.number.label), [
      for (var i = 0; i < all.length; i++)
        if (products[i] / pMax > 0.75) all[i].number.label,
    ]);
    final resultTable = tester.widget<DataTable>(table);
    expect(resultTable.columns.length, 11);
    expect(resultTable.rows.length, 150);
    expect(
        resultTable.rows.first.cells
            .skip(4)
            .take(6)
            .map((cell) => (cell.child as Text).data),
        [
          for (final value in [
            firstCut.start,
            firstCut.end,
            firstCut.end - firstCut.start,
            (firstCut.start + firstCut.end) / 2,
            products.first,
            products.first / pMax,
          ])
            value.toStringAsPrecision(6),
        ]);

    await tester.enterText(alpha2, '1');
    await tester.pumpAndSettle();
    expect(cutoff(), 0.8);
    expect(curves(), isEmpty);
    expect(tester.widget<DataTable>(table).rows.length, 150);

    await tester.enterText(alpha1, '1');
    await tester.enterText(alpha2, '0');
    await tester.pumpAndSettle();
    expect(curves(), isEmpty);
    expect(find.textContaining('pmax = 0.00000'), findsOneWidget);

    await tester.enterText(alpha1, '0');
    await tester.enterText(alpha2, '0');
    await tester.pumpAndSettle();
    expect(cutoff(), 0);

    await tester.enterText(alpha2, '1,1');
    await tester.pumpAndSettle();
    expect(find.text('Введите α₂ от 0 до 1.'), findsOneWidget);
    expect(chart, findsOneWidget);
    expect(cutoff(), 0);
    await showStage('Этап 1 (α₁)');
    expect(cutoff(), 0);
  });
}
