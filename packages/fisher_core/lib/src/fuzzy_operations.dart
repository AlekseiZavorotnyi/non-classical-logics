import 'dart:math' as math;

import 'fuzzy_number.dart';

enum FuzzyOperation { add, subtract, multiply, divide }

extension FuzzyOperationLabel on FuzzyOperation {
  String get symbol {
    switch (this) {
      case FuzzyOperation.add:
        return '+';
      case FuzzyOperation.subtract:
        return '-';
      case FuzzyOperation.multiply:
        return '×';
      case FuzzyOperation.divide:
        return '÷';
    }
  }

  double calculate(double a, double b) {
    switch (this) {
      case FuzzyOperation.add:
        return a + b;
      case FuzzyOperation.subtract:
        return a - b;
      case FuzzyOperation.multiply:
        return a * b;
      case FuzzyOperation.divide:
        return a / b;
    }
  }
}

class FuzzyOperations {
  FuzzyOperations._();

  static FuzzyNumber combine(
    FuzzyNumber a,
    FuzzyNumber b,
    FuzzyOperation operation, {
    int resultPoints = 161,
  }) {
    if (resultPoints < 3) {
      throw ArgumentError.value(
          resultPoints, 'resultPoints', 'At least 3 points are required.');
    }

    if (a.k1 != null && a.k2 != null && b.k1 != null && b.k2 != null) {
      return _combineFisher(a, b, operation, resultPoints);
    }

    final pairs = <_OperationPoint>[];
    var minResult = double.infinity;
    var maxResult = -double.infinity;
    final denominatorCutoff = math.max(1e-10, b.maxX * 1e-5);

    for (final pa in a.points) {
      for (final pb in b.points) {
        if (pa.membership <= 0.0001 || pb.membership <= 0.0001) continue;
        if (operation == FuzzyOperation.divide &&
            pb.x.abs() <= denominatorCutoff) {
          continue;
        }
        final result = operation.calculate(pa.x, pb.x);
        if (!result.isFinite) continue;
        final membership = math.min(pa.membership, pb.membership).toDouble();
        pairs.add(_OperationPoint(result, membership));
        minResult = math.min(minResult, result).toDouble();
        maxResult = math.max(maxResult, result).toDouble();
      }
    }

    if (pairs.isEmpty || !minResult.isFinite || !maxResult.isFinite) {
      throw StateError('Не удалось вычислить результат операции.');
    }
    if (maxResult == minResult) {
      final padding = math.max(0.5, maxResult.abs() * 1e-6);
      minResult -= padding;
      maxResult += padding;
    }
    if (!(maxResult - minResult).isFinite) {
      throw StateError('Интервал результата выходит за числовой диапазон.');
    }

    final mode = operation.calculate(a.peakX, b.peakX);
    final center = mode.isFinite ? mode.clamp(minResult, maxResult) : minResult;
    final leftCount = center == minResult
        ? 0
        : center == maxResult
            ? resultPoints - 1
            : resultPoints ~/ 2;
    final rightCount = resultPoints - 1 - leftCount;
    final values = List<double>.filled(resultPoints, 0.0);

    for (final pair in pairs) {
      var index = leftCount;
      if (pair.x < center) {
        final fraction =
            math.pow((center - pair.x) / (center - minResult), 1 / 3);
        index -= (fraction * leftCount).round();
      } else if (pair.x > center) {
        final fraction =
            math.pow((pair.x - center) / (maxResult - center), 1 / 3);
        index += (fraction * rightCount).round();
      }
      values[index] = math.max(values[index], pair.membership);
    }

    _interpolateEmptyBuckets(values);
    final resultGrid = <FuzzyPoint>[];
    for (var i = 0; i < resultPoints; i++) {
      final double x;
      if (i < leftCount) {
        final fraction = (leftCount - i) / leftCount;
        x = center - (center - minResult) * fraction * fraction * fraction;
      } else if (i > leftCount) {
        final fraction = (i - leftCount) / rightCount;
        x = center + (maxResult - center) * fraction * fraction * fraction;
      } else {
        x = center.toDouble();
      }
      resultGrid.add(FuzzyPoint(x, values[i]));
    }

    return FuzzyNumber(
      label: '${a.label} ${operation.symbol} ${b.label}',
      points: resultGrid,
    );
  }

  static FuzzyNumber _combineFisher(
    FuzzyNumber a,
    FuzzyNumber b,
    FuzzyOperation operation,
    int resultPoints,
  ) {
    final floor = math.max(1e-10, b.maxX * 1e-5);
    final peak = operation == FuzzyOperation.divide && b.peakX < floor
        ? b.membershipAt(floor)
        : 1.0;
    if (peak <= 0) {
      throw StateError('Не удалось вычислить результат операции.');
    }

    final cuts = List.generate(resultPoints, (i) {
      final t = i / (resultPoints - 1);
      final alpha = peak * t * t;
      final bounds = _fisherResultCut(a, b, operation, floor, alpha);
      return (alpha: alpha, start: bounds.start, end: bounds.end);
    });
    final support = cuts.first;
    final top = cuts.last;
    final center = top.start + (top.end - top.start) / 2;
    final leftCount = center == support.start
        ? 0
        : center == support.end
            ? resultPoints - 1
            : resultPoints ~/ 2;
    final rightCount = resultPoints - 1 - leftCount;
    if (support.end <= support.start ||
        !(support.end - support.start).isFinite) {
      throw StateError('Интервал результата выходит за числовой диапазон.');
    }

    final points = <FuzzyPoint>[];
    for (var i = 0; i < resultPoints; i++) {
      final span =
          i < leftCount ? support.start - center : support.end - center;
      final count = i < leftCount ? leftCount : rightCount;
      final t = count == 0 ? 0.0 : (i - leftCount).abs() / count;
      final x = i == 0
          ? support.start
          : i == resultPoints - 1
              ? support.end
              : center + span * t * t * t;
      final beforePeak = x < top.start;
      var lo = 0;
      var hi = cuts.length - 1;
      while (hi - lo > 1) {
        final mid = (lo + hi) ~/ 2;
        final cut = cuts[mid];
        if (beforePeak ? x >= cut.start : x <= cut.end) {
          lo = mid;
        } else {
          hi = mid;
        }
      }
      final x0 = beforePeak ? cuts[lo].start : cuts[lo].end;
      final x1 = beforePeak ? cuts[hi].start : cuts[hi].end;
      final fraction = x0 == x1 ? 0.0 : ((x - x0) / (x1 - x0)).clamp(0.0, 1.0);
      final membership = x >= top.start && x <= top.end
          ? peak
          : cuts[lo].alpha + fraction * (cuts[hi].alpha - cuts[lo].alpha);
      points.add(FuzzyPoint(x, membership));
    }
    return FuzzyNumber(
        label: '${a.label} ${operation.symbol} ${b.label}', points: points);
  }

  static ({double start, double end}) _fisherResultCut(
    FuzzyNumber a,
    FuzzyNumber b,
    FuzzyOperation operation,
    double floor,
    double alpha,
  ) {
    final left = a.alphaCutBounds(alpha)!;
    final right = b.alphaCutBounds(alpha)!;
    return switch (operation) {
      FuzzyOperation.add => (
          start: left.start + right.start,
          end: left.end + right.end
        ),
      FuzzyOperation.subtract => (
          start: left.start - right.end,
          end: left.end - right.start
        ),
      FuzzyOperation.multiply => (
          start: left.start * right.start,
          end: left.end * right.end
        ),
      FuzzyOperation.divide => (
          start: left.start / math.max(floor, right.end),
          end: left.end / math.max(floor, right.start),
        ),
    };
  }

  static void _interpolateEmptyBuckets(List<double> values) {
    final populated = <int>[];
    for (var i = 0; i < values.length; i++) {
      if (values[i] > 0) populated.add(i);
    }
    for (var p = 1; p < populated.length; p++) {
      final left = populated[p - 1];
      final right = populated[p];
      if (right - left <= 1) continue;
      final leftValue = values[left];
      final rightValue = values[right];
      for (var i = left + 1; i < right; i++) {
        final t = (i - left) / (right - left);
        values[i] = leftValue + (rightValue - leftValue) * t;
      }
    }
  }

  static int compareByCentroid(FuzzyNumber a, FuzzyNumber b) {
    return a.centroid.compareTo(b.centroid);
  }
}

class _OperationPoint {
  const _OperationPoint(this.x, this.membership);
  final double x;
  final double membership;
}
