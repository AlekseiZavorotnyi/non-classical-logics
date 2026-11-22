import 'dart:math';

import 'fisher_distribution.dart';
import 'fuzzy_number.dart';

class FuzzyGenerator {
  FuzzyGenerator._();

  static List<FuzzyNumber> generate({
    required int count,
    required int k1,
    required int k2,
    int? seed,
  }) {
    if (count < 100 || count > 300) {
      throw ArgumentError(
          'Количество нечётких величин должно быть от 100 до 300.');
    }
    FisherDistribution.validateParameters(k1, k2);

    final random = Random(seed);
    final result = <FuzzyNumber>[];
    for (var i = 0; i < count; i++) {
      final sampledScale = _sampleRatioOfSquares(k1, k2, random);
      result.add(FuzzyNumber.fromDistribution(
        label: 'A${(i + 1).toString().padLeft(3, '0')}',
        k1: k1,
        k2: k2,
        scale: sampledScale,
        sampleCount: 81,
      ));
    }
    return result;
  }

  static double _sampleRatioOfSquares(int k1, int k2, Random random) {
    var numerator = 0.0;
    var denominator = 0.0;
    for (var i = 0; i < k1; i++) {
      final z = _standardNormal(random);
      numerator += z * z;
    }
    for (var i = 0; i < k2; i++) {
      final z = _standardNormal(random);
      denominator += z * z;
    }
    if (numerator == 0 || denominator == 0) {
      return _sampleRatioOfSquares(k1, k2, random);
    }
    return numerator / denominator;
  }

  static double _standardNormal(Random random) {
    final u1 = 1.0 - random.nextDouble();
    final u2 = random.nextDouble();
    return sqrt(-2.0 * log(u1)) * cos(2.0 * pi * u2);
  }
}
