import 'dart:math' as math;

class FisherDistribution {
  FisherDistribution._();

  static void validateParameters(int k1, int k2) {
    if (k1 < 2 || k2 < 1) {
      throw ArgumentError('Для варианта 11 требуется k1 >= 2 и k2 >= 1.');
    }
  }

  static double pdf(double x, {required int k1, required int k2}) {
    validateParameters(k1, k2);
    if (x < 0 || !x.isFinite) return 0;

    final a = k1 / 2.0;
    final b = k2 / 2.0;
    final logC = logGamma(a + b) - logGamma(a) - logGamma(b);

    if (x == 0) {
      return k1 == 2 ? math.exp(logC) : 0.0;
    }

    final logValue =
        logC + (a - 1.0) * math.log(x) - (a + b) * math.log(1.0 + x);
    if (logValue < -745) return 0.0;
    if (logValue > 709) return double.infinity;
    return math.exp(logValue);
  }

  static double mode(int k1, int k2) {
    validateParameters(k1, k2);
    return k1 <= 2 ? 0.0 : (k1 - 2.0) / (k2 + 2.0);
  }

  static double maximumPdf(int k1, int k2) {
    return pdf(mode(k1, k2), k1: k1, k2: k2);
  }

  static double membership(double x, {required int k1, required int k2}) {
    if (x < 0) return 0;
    final maximum = maximumPdf(k1, k2);
    if (maximum <= 0 || !maximum.isFinite) return 0;
    final value = pdf(x, k1: k1, k2: k2) / maximum;
    return value.clamp(0.0, 1.0).toDouble();
  }

  static double suggestedSupportMax(int k1, int k2) {
    validateParameters(k1, k2);
    final peak = mode(k1, k2);
    final peakDensity = maximumPdf(k1, k2);
    var x = math.max(1.0, peak * 1.5 + 0.5).toDouble();
    for (var i = 0; i < 80; i++) {
      final tailMembership = pdf(x, k1: k1, k2: k2) / peakDensity;
      if (tailMembership < 0.001) break;
      x *= 1.6;
    }
    return x;
  }

  static double logGamma(double z) {
    const coefficients = <double>[
      676.5203681218851,
      -1259.1392167224028,
      771.32342877765313,
      -176.61502916214059,
      12.507343278686905,
      -0.13857109526572012,
      9.9843695780195716e-6,
      1.5056327351493116e-7,
    ];

    if (z <= 0 || z.isNaN) {
      throw ArgumentError.value(z, 'z', 'Gamma argument must be positive.');
    }
    if (z < 0.5) {
      return math.log(math.pi) -
          math.log(math.sin(math.pi * z)) -
          logGamma(1.0 - z);
    }

    final shifted = z - 1.0;
    var sum = 0.99999999999980993;
    for (var i = 0; i < coefficients.length; i++) {
      sum += coefficients[i] / (shifted + i + 1.0);
    }
    final t = shifted + 7.5;
    return 0.5 * math.log(2.0 * math.pi) +
        (shifted + 0.5) * math.log(t) -
        t +
        math.log(sum);
  }
}
