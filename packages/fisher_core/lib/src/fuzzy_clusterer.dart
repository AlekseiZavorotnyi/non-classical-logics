import 'dart:math';

import 'fuzzy_number.dart';

enum FuzzyClusterCriterion { profile, centroid }

class FuzzyClusterResult {
  const FuzzyClusterResult(
      {required this.assignments,
      required this.clusterCount,
      this.criterion = FuzzyClusterCriterion.profile});

  final List<int> assignments;
  final int clusterCount;
  final FuzzyClusterCriterion criterion;

  List<List<int>> get members {
    final groups = List<List<int>>.generate(clusterCount, (_) => <int>[]);
    for (var i = 0; i < assignments.length; i++) {
      groups[assignments[i]].add(i);
    }
    return groups;
  }

  List<int> get sizes => members.map((group) => group.length).toList();
}

class FuzzyClusterer {
  FuzzyClusterer._();

  static FuzzyClusterResult cluster(
    List<FuzzyNumber> values, {
    required int clusterCount,
    FuzzyClusterCriterion criterion = FuzzyClusterCriterion.profile,
    int maxIterations = 100,
    int? seed,
  }) {
    if (maxIterations < 1) {
      throw ArgumentError.value(maxIterations, 'maxIterations');
    }
    if (values.isEmpty) throw ArgumentError('Сначала сгенерируйте набор.');
    if (clusterCount < 2 || clusterCount > values.length) {
      throw ArgumentError(
          'Количество кластеров должно быть от 2 до числа элементов.');
    }

    final raw = switch (criterion) {
      FuzzyClusterCriterion.profile =>
        values.map((item) => item.clusteringFeatures()).toList(),
      FuzzyClusterCriterion.centroid => _centroidFeatures(values),
    };
    final featureCount = raw.first.length;
    final means = List<double>.filled(featureCount, 0.0);
    final deviations = List<double>.filled(featureCount, 0.0);

    for (final vector in raw) {
      for (var j = 0; j < featureCount; j++) {
        means[j] += vector[j] / raw.length;
      }
    }
    for (final vector in raw) {
      for (var j = 0; j < featureCount; j++) {
        final delta = vector[j] - means[j];
        deviations[j] += delta * delta / raw.length;
      }
    }
    for (var j = 0; j < featureCount; j++) {
      deviations[j] = sqrt(deviations[j]);
      if (deviations[j] < 1e-12) deviations[j] = 1.0;
    }

    final normalized = raw
        .map((vector) => List<double>.generate(
              featureCount,
              (j) => (vector[j] - means[j]) / deviations[j],
            ))
        .toList();

    final random = Random(seed);
    final centers = _initializePlusPlus(normalized, clusterCount, random);
    final assignments = List<int>.filled(values.length, -1);

    for (var iteration = 0; iteration < maxIterations; iteration++) {
      var changed = false;
      for (var i = 0; i < normalized.length; i++) {
        final nearest = _nearestCenter(normalized[i], centers, assignments[i]);
        if (assignments[i] != nearest) {
          assignments[i] = nearest;
          changed = true;
        }
      }

      final sums = List<List<double>>.generate(
        clusterCount,
        (_) => List<double>.filled(featureCount, 0.0),
      );
      final counts = List<int>.filled(clusterCount, 0);
      for (var i = 0; i < normalized.length; i++) {
        final cluster = assignments[i];
        counts[cluster]++;
        for (var j = 0; j < featureCount; j++) {
          sums[cluster][j] += normalized[i][j];
        }
      }

      for (var c = 0; c < clusterCount; c++) {
        if (counts[c] != 0) continue;
        var farthest = -1;
        var greatestDistance = -1.0;
        for (var i = 0; i < normalized.length; i++) {
          final source = assignments[i];
          if (counts[source] <= 1) continue;
          final distance = _squaredDistance(normalized[i], centers[source]);
          if (distance > greatestDistance) {
            farthest = i;
            greatestDistance = distance;
          }
        }
        final source = assignments[farthest];
        assignments[farthest] = c;
        counts[source]--;
        counts[c]++;
        for (var j = 0; j < featureCount; j++) {
          final value = normalized[farthest][j];
          sums[source][j] -= value;
          sums[c][j] = value;
        }
        changed = true;
      }

      for (var c = 0; c < clusterCount; c++) {
        centers[c] =
            List<double>.generate(featureCount, (j) => sums[c][j] / counts[c]);
      }
      if (!changed) break;
    }
    return FuzzyClusterResult(
        assignments: List<int>.unmodifiable(assignments),
        clusterCount: clusterCount,
        criterion: criterion);
  }

  static List<List<double>> _centroidFeatures(List<FuzzyNumber> values) {
    final centroids = values.map((value) => value.centroid).toList();
    final scale =
        centroids.fold(0.0, (largest, value) => max(largest, value.abs()));
    return [
      for (final value in centroids) [scale == 0 ? 0.0 : value / scale]
    ];
  }

  static List<List<double>> _initializePlusPlus(
    List<List<double>> vectors,
    int k,
    Random random,
  ) {
    final centers = <List<double>>[];
    centers.add(List<double>.from(vectors[random.nextInt(vectors.length)]));

    while (centers.length < k) {
      final distances = vectors.map((vector) {
        var best = double.infinity;
        for (final center in centers) {
          best = min(best, _squaredDistance(vector, center)).toDouble();
        }
        return best;
      }).toList();
      final total = distances.fold<double>(0.0, (sum, item) => sum + item);
      var selected = -1;
      if (total <= 1e-12) {
        for (var i = 0; i < vectors.length; i++) {
          if (!centers
              .any((center) => _squaredDistance(center, vectors[i]) < 1e-12)) {
            selected = i;
            break;
          }
        }
      } else {
        final target = random.nextDouble() * total;
        var cumulative = 0.0;
        for (var i = 0; i < distances.length; i++) {
          cumulative += distances[i];
          if (cumulative >= target) {
            selected = i;
            break;
          }
        }
      }
      selected = selected < 0 ? random.nextInt(vectors.length) : selected;
      centers.add(List<double>.from(vectors[selected]));
    }
    return centers;
  }

  static int _nearestCenter(
    List<double> vector,
    List<List<double>> centers,
    int currentCenter,
  ) {
    var selected = currentCenter < 0 ? 0 : currentCenter;
    var best = _squaredDistance(vector, centers[selected]);
    for (var i = 0; i < centers.length; i++) {
      final distance = _squaredDistance(vector, centers[i]);
      if (distance < best) {
        best = distance;
        selected = i;
      }
    }
    return selected;
  }

  static double _squaredDistance(List<double> a, List<double> b) {
    var total = 0.0;
    for (var i = 0; i < a.length; i++) {
      final delta = a[i] - b[i];
      total += delta * delta;
    }
    return total;
  }
}
