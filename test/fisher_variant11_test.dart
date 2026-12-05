import 'package:flutter_test/flutter_test.dart';
import 'package:fisher_core/fisher_core.dart';

void main() {
  group('Fisher distribution', () {
    test('normalized membership reaches one at the mode', () {
      const k1 = 6;
      const k2 = 10;
      final mode = FisherDistribution.mode(k1, k2);
      expect(FisherDistribution.membership(mode, k1: k1, k2: k2),
          closeTo(1.0, 1e-10));
    });

    test('density is zero for negative x', () {
      expect(FisherDistribution.pdf(-1, k1: 6, k2: 10), 0);
    });
  });

  group('Fuzzy numbers and operations', () {
    late FuzzyNumber a;
    late FuzzyNumber b;

    setUp(() {
      a = FuzzyNumber.fromDistribution(label: 'A', k1: 6, k2: 10);
      b = FuzzyNumber.fromDistribution(label: 'B', k1: 8, k2: 10);
    });

    test('sampled distribution includes the original mode', () {
      final mode = FisherDistribution.mode(6, 10);
      expect(a.peakX, mode);
      expect(a.membershipAt(mode), 1.0);
      expect(a.centroid.isFinite, isTrue);
    });

    test('centroid comparison orders profiles with different parameters', () {
      expect(FuzzyOperations.compareByCentroid(a, b), lessThan(0));
      expect(FuzzyOperations.compareByCentroid(a, a), 0);
    });

    for (final operation in FuzzyOperation.values) {
      test('arithmetic returns finite samples for ${operation.name}', () {
        final result = FuzzyOperations.combine(a, b, operation);
        expect(result.points.length, 161);
        expect(result.points.every((point) => point.x.isFinite), isTrue);
        expect(result.points.map((point) => point.membership),
            everyElement(inInclusiveRange(0, 1)));
        expect(result.centroid.isFinite, isTrue);
        final peak =
            result.points.indexWhere((point) => point.x == result.peakX);
        for (var i = 1; i < result.points.length; i++) {
          expect(result.points[i].x, greaterThan(result.points[i - 1].x));
          final change =
              result.points[i].membership - result.points[i - 1].membership;
          expect(i <= peak ? change : -change, greaterThanOrEqualTo(0));
        }
      });
    }

    test('division remains finite when the denominator peaks at zero', () {
      final denominator =
          FuzzyNumber.fromDistribution(label: 'B', k1: 2, k2: 10);
      final result =
          FuzzyOperations.combine(a, denominator, FuzzyOperation.divide);
      expect(result.points.length, 161);
      expect(result.points.every((point) => point.x.isFinite), isTrue);
      expect(result.centroid.isFinite, isTrue);
    });

    test('extension-principle addition returns a sampled fuzzy number', () {
      final sum = FuzzyOperations.combine(a, b, FuzzyOperation.add);
      expect(sum.points.length, 161);
      expect(sum.centroid, greaterThan(a.centroid));
      expect(sum.centroid, greaterThan(b.centroid));
    });
  });

  test('alpha-cut width interpolates crossings and supports peak plateaus', () {
    final profile = FuzzyNumber(label: 'A', points: const [
      FuzzyPoint(0, 0),
      FuzzyPoint(2, 1),
      FuzzyPoint(3, 1),
      FuzzyPoint(5, 0),
    ]);
    expect(profile.alphaCut(0.5), [(start: 1.0, end: 4.0)]);
    expect(profile.alphaCut(1), [(start: 2.0, end: 3.0)]);
    expect(profile.alphaCutWidth(0.5), closeTo(3, 1e-12));
    expect(profile.alphaCutWidth(1), closeTo(1, 1e-12));
    expect(profile.alphaCut(0), [(start: 0.0, end: 5.0)]);
    expect(profile.alphaCutWidth(0), 5);
    expect(() => profile.alphaCutWidth(-0.1), throwsArgumentError);
  });

  test('alpha cuts retain disjoint intervals and isolated peaks', () {
    final profile = FuzzyNumber(label: 'A', points: const [
      FuzzyPoint(0, 0),
      FuzzyPoint(2, 1),
      FuzzyPoint(4, 0),
      FuzzyPoint(6, 1),
      FuzzyPoint(8, 0),
    ]);
    expect(profile.alphaCut(0.5), [
      (start: 1.0, end: 3.0),
      (start: 5.0, end: 7.0),
    ]);
    expect(profile.alphaCutWidth(0.5), 4);
    expect(profile.alphaCut(1), [
      (start: 2.0, end: 2.0),
      (start: 6.0, end: 6.0),
    ]);
  });

  test('generator samples unscaled profiles from the parameter ranges', () {
    final values = FuzzyGenerator.generate(
      count: 100,
      k1: 6,
      maxK1: 12,
      k2: 10,
      maxK2: 16,
      seed: 7,
    );
    expect(values.length, 100);
    expect(values.map((value) => value.label),
        List.generate(100, (index) => (index + 1).toString()));
    expect(
        values.map((value) => value.k1), everyElement(inInclusiveRange(6, 12)));
    expect(values.map((value) => value.k2),
        everyElement(inInclusiveRange(10, 16)));
    expect(values.map((value) => (value.k1, value.k2)).toSet().length,
        greaterThan(1));
    for (final value in values) {
      expect(value.peakX, FisherDistribution.mode(value.k1!, value.k2!));
    }
  });

  test('k-means assigns every generated value to a cluster', () {
    final values = FuzzyGenerator.generate(
      count: 100,
      k1: 6,
      maxK1: 12,
      k2: 10,
      maxK2: 16,
      seed: 11,
    );
    final result =
        FuzzyClusterer.cluster(values, clusterCount: 3, alpha: 0.5, seed: 2);
    expect(result.assignments.length, 100);
    expect(result.sizes.fold<int>(0, (sum, count) => sum + count), 100);
    expect(result.sizes, everyElement(greaterThan(0)));
  });

  test('k-means groups alpha-cut boundaries for profiles with equal centers',
      () {
    final values = [
      for (final halfWidth in [2.0, 2.1, 10.0, 10.1])
        FuzzyNumber(label: '$halfWidth', points: [
          FuzzyPoint(-halfWidth, 0),
          const FuzzyPoint(0, 1),
          FuzzyPoint(halfWidth, 0),
        ]),
    ];
    final result =
        FuzzyClusterer.cluster(values, clusterCount: 2, alpha: 0.5, seed: 2);
    expect(result.alpha, 0.5);
    expect(
        result.members,
        unorderedEquals([
          [0, 1],
          [2, 3]
        ]));
  });

  test('k-means keeps all requested clusters when inputs coincide', () {
    final value = FuzzyNumber.fromDistribution(label: 'A', k1: 2, k2: 1);
    final result = FuzzyClusterer.cluster(List.filled(6, value),
        clusterCount: 5, alpha: 1, seed: 2);
    expect(result.members.length, 5);
    expect(result.sizes, everyElement(greaterThan(0)));
    expect(result.sizes.fold<int>(0, (sum, count) => sum + count), 6);
  });
}
