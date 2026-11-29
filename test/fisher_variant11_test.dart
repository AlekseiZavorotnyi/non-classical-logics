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
      a = FuzzyNumber.fromDistribution(label: 'A', k1: 6, k2: 10, scale: 0.8);
      b = FuzzyNumber.fromDistribution(label: 'B', k1: 6, k2: 10, scale: 1.4);
    });

    test('sampled distribution includes the scaled mode', () {
      const scale = 0.8;
      final mode = FisherDistribution.mode(6, 10) * scale;
      expect(a.peakX, mode);
      expect(a.membershipAt(mode), 1.0);
      expect(a.centroid.isFinite, isTrue);
    });

    test('centroid comparison orders two differently scaled values', () {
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
      });
    }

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
    expect(profile.alphaCutWidth(0.5), closeTo(3, 1e-12));
    expect(profile.alphaCutWidth(1), closeTo(1, 1e-12));
    expect(() => profile.alphaCutWidth(0), throwsArgumentError);
  });

  test('generator creates the requested number of fuzzy values', () {
    final values = FuzzyGenerator.generate(count: 100, k1: 6, k2: 10, seed: 7);
    expect(values.length, 100);
    expect(values.every((value) => value.scale != null && value.scale! > 0),
        isTrue);
  });

  test('k-means assigns every generated value to a cluster', () {
    final values = FuzzyGenerator.generate(count: 100, k1: 6, k2: 10, seed: 11);
    final result = FuzzyClusterer.cluster(values, clusterCount: 3, seed: 2);
    expect(result.assignments.length, 100);
    expect(result.sizes.fold<int>(0, (sum, count) => sum + count), 100);
    expect(result.sizes, everyElement(greaterThan(0)));
  });

  test('k-means keeps all requested clusters when inputs coincide', () {
    final value = FuzzyNumber.fromDistribution(label: 'A', k1: 2, k2: 1);
    final result =
        FuzzyClusterer.cluster(List.filled(6, value), clusterCount: 5, seed: 2);
    expect(result.members.length, 5);
    expect(result.sizes, everyElement(greaterThan(0)));
    expect(result.sizes.fold<int>(0, (sum, count) => sum + count), 6);
  });
}
