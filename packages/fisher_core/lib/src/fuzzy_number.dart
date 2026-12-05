import 'dart:math' as math;

import 'fisher_distribution.dart';

class FuzzyPoint {
  const FuzzyPoint(this.x, this.membership);

  final double x;
  final double membership;
}

class FuzzyNumber {
  FuzzyNumber({
    required this.label,
    required List<FuzzyPoint> points,
    this.k1,
    this.k2,
  }) : points = List<FuzzyPoint>.unmodifiable(points) {
    if (this.points.length < 2) {
      throw ArgumentError('A fuzzy number must contain at least two points.');
    }
  }

  factory FuzzyNumber.fromDistribution({
    required String label,
    required int k1,
    required int k2,
    int sampleCount = 121,
  }) {
    FisherDistribution.validateParameters(k1, k2);
    if (sampleCount < 2) {
      throw ArgumentError.value(
          sampleCount, 'sampleCount', 'At least two samples are required.');
    }

    final maximumDensity = FisherDistribution.maximumPdf(k1, k2);
    if (!maximumDensity.isFinite || maximumDensity <= 0) {
      throw ArgumentError(
          'Не удалось вычислить плотность для заданных k₁ и k₂.');
    }
    final mode = FisherDistribution.mode(k1, k2);
    final right = FisherDistribution.suggestedSupportMax(k1, k2);
    final modeIndex = mode > 0 ? sampleCount ~/ 3 : 0;
    final samples = <FuzzyPoint>[];
    for (var i = 0; i < sampleCount; i++) {
      final double x;
      if (i <= modeIndex) {
        x = modeIndex == 0 ? 0.0 : mode * (i / modeIndex);
      } else {
        final fraction = (i - modeIndex) / (sampleCount - 1 - modeIndex);
        final start = modeIndex == 0 ? 0.0 : mode;
        x = start + (right - start) * fraction * fraction * fraction;
      }
      final density = FisherDistribution.pdf(x, k1: k1, k2: k2);
      final membership = (density / maximumDensity).clamp(0.0, 1.0).toDouble();
      if (!x.isFinite || (samples.isNotEmpty && x <= samples.last.x)) {
        throw ArgumentError('Параметры выходят за числовой диапазон.');
      }
      samples.add(FuzzyPoint(x, membership));
    }
    return FuzzyNumber(label: label, points: samples, k1: k1, k2: k2);
  }

  final String label;
  final List<FuzzyPoint> points;
  final int? k1;
  final int? k2;

  double get minX => points.first.x;
  double get maxX => points.last.x;

  double get peakX {
    var best = points.first;
    for (final point in points.skip(1)) {
      if (point.membership > best.membership) best = point;
    }
    return best.x;
  }

  double membershipAt(double x) {
    if (!x.isFinite || x < minX || x > maxX) return 0;
    var low = 0;
    var high = points.length - 1;
    while (low <= high) {
      final middle = (low + high) >> 1;
      final point = points[middle];
      if (point.x == x) return point.membership;
      if (point.x < x) {
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    final rightIndex = low.clamp(1, points.length - 1).toInt();
    final left = points[rightIndex - 1];
    final right = points[rightIndex];
    final width = right.x - left.x;
    if (width == 0) return left.membership;
    final t = (x - left.x) / width;
    return (left.membership + (right.membership - left.membership) * t)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  /// Connected intervals of the piecewise-linear profile at or above [alpha].
  List<({double start, double end})> alphaCut(double alpha) {
    if (!alpha.isFinite || alpha < 0 || alpha > 1) {
      throw ArgumentError.value(alpha, 'alpha', 'Укажите уровень 0 ≤ α ≤ 1.');
    }

    final intervals = <({double start, double end})>[];
    for (var i = 1; i < points.length; i++) {
      final left = points[i - 1];
      final right = points[i];
      final leftInside = left.membership >= alpha;
      final rightInside = right.membership >= alpha;
      if (!leftInside && !rightInside) continue;

      var start = left.x;
      var end = right.x;
      if (leftInside != rightInside) {
        final crossing = left.membership == alpha
            ? left.x
            : right.membership == alpha
                ? right.x
                : left.x +
                    (right.x - left.x) *
                        ((alpha - left.membership) /
                            (right.membership - left.membership));
        if (leftInside) {
          end = crossing;
        } else {
          start = crossing;
        }
      }
      if (intervals.isNotEmpty && intervals.last.end == start) {
        intervals[intervals.length - 1] =
            (start: intervals.last.start, end: end);
      } else {
        intervals.add((start: start, end: end));
      }
    }
    return intervals;
  }

  double alphaCutWidth(double alpha) =>
      alphaCut(alpha).fold(0.0, (width, cut) => width + (cut.end - cut.start));

  /// The outer bounds of the cut, or null if no point reaches [alpha].
  ({double start, double end})? alphaCutBounds(double alpha) {
    final cuts = alphaCut(alpha);
    return cuts.isEmpty ? null : (start: cuts.first.start, end: cuts.last.end);
  }

  double get centroid {
    final xScale = math.max(minX.abs(), maxX.abs());
    if (xScale == 0) return peakX;
    var area = 0.0;
    var firstMoment = 0.0;
    for (var i = 1; i < points.length; i++) {
      final p0 = points[i - 1];
      final p1 = points[i];
      final dx = p1.x / xScale - p0.x / xScale;
      final segmentArea = dx * (p0.membership + p1.membership) / 2;
      area += segmentArea;
      firstMoment += (p0.x / xScale) * segmentArea +
          dx * (dx / 6) * (p0.membership + 2 * p1.membership);
    }
    if (area <= 0 || !area.isFinite) return peakX;
    return (firstMoment / area) * xScale;
  }
}
