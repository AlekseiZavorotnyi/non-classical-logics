import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fisher_fuzzy_flutter/main.dart';

void main() {
  testWidgets('assigned values are used in operations', (tester) async {
    await tester.pumpWidget(const FisherFuzzyApp());
    await tester.enterText(find.widgetWithText(TextField, 'Масштаб'), '3');
    await tester.tap(find.text('Присвоить величину'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Операции'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сравнить'));
    await tester.pumpAndSettle();
    expect(find.textContaining('A > B по центроиду'), findsOneWidget);

    await tester.tap(find.text('Вычислить'));
    await tester.pumpAndSettle();
    expect(find.text('Результат: A + B'), findsOneWidget);
  });

  testWidgets('generated values are available for clustering', (tester) async {
    await tester.pumpWidget(const FisherFuzzyApp());
    await tester.tap(find.text('Генерация'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сгенерировать набор'));
    await tester.pumpAndSettle();
    expect(find.text('Создано величин: 150'), findsOneWidget);

    await tester.tap(find.text('Кластеры'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Выполнить кластеризацию'));
    await tester.pumpAndSettle();
    expect(find.text('Кластеров: 3'), findsOneWidget);
  });
}
