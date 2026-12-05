import 'dart:math';

import 'fisher_distribution.dart';
import 'fuzzy_number.dart';

class FuzzyGenerator {
  FuzzyGenerator._();

  static List<FuzzyNumber> generate({
    required int count,
    required int k1,
    required int k2,
    int? maxK1,
    int? maxK2,
    int? seed,
  }) {
    if (count < 100 || count > 300) {
      throw ArgumentError(
          'Количество нечётких величин должно быть от 100 до 300.');
    }
    FisherDistribution.validateParameters(k1, k2);
    final lastK1 = maxK1 ?? k1;
    final lastK2 = maxK2 ?? k2;
    if (lastK1 < k1 || lastK2 < k2) {
      throw ArgumentError('Верхняя граница k₁ или k₂ меньше нижней.');
    }

    final random = Random(seed);
    final result = <FuzzyNumber>[];
    for (var i = 0; i < count; i++) {
      result.add(FuzzyNumber.fromDistribution(
        label: (i + 1).toString(),
        k1: _sampleDegree(k1, lastK1, random),
        k2: _sampleDegree(k2, lastK2, random),
        sampleCount: 81,
      ));
    }
    return result;
  }

  static int _sampleDegree(int first, int last, Random random) {
    final count = last - first + 1;
    if (count <= 0x100000000) return first + random.nextInt(count);
    return first + (random.nextDouble() * count).floor();
  }
}
