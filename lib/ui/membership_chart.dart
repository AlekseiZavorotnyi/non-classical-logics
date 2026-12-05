import 'package:flutter/material.dart';

import 'package:fisher_core/fisher_core.dart';

class MembershipCurve {
  const MembershipCurve(this.number, {this.color});

  final FuzzyNumber number;
  final Color? color;
}

class MembershipChart extends StatelessWidget {
  MembershipChart({
    super.key,
    required FuzzyNumber number,
    required this.scale,
    this.xRange,
  })  : curves = [MembershipCurve(number)],
        minimumMembership = null;

  const MembershipChart.clustered({
    super.key,
    required this.curves,
    required this.scale,
    this.minimumMembership,
    this.xRange,
  });

  final List<MembershipCurve> curves;
  final double scale;
  final double? minimumMembership;
  final ({double start, double end})? xRange;

  @override
  Widget build(BuildContext context) {
    if (curves.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 240 * scale,
      width: double.infinity,
      child: CustomPaint(
        painter: _MembershipChartPainter(
            curves, Theme.of(context).colorScheme, minimumMembership, xRange),
      ),
    );
  }
}

class _MembershipChartPainter extends CustomPainter {
  _MembershipChartPainter(
      this.curves, this.scheme, this.minimumMembership, this.xRange);

  final List<MembershipCurve> curves;
  final ColorScheme scheme;
  final double? minimumMembership;
  final ({double start, double end})? xRange;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 48.0;
    const right = 16.0;
    const top = 14.0;
    const bottom = 32.0;
    final plot =
        Rect.fromLTRB(left, top, size.width - right, size.height - bottom);
    if (plot.width <= 1 || plot.height <= 1) return;

    var minX = curves.first.number.minX;
    var maxX = curves.first.number.maxX;
    for (final curve in curves.skip(1)) {
      if (curve.number.minX < minX) minX = curve.number.minX;
      if (curve.number.maxX > maxX) maxX = curve.number.maxX;
    }
    final range = xRange;
    if (range != null) {
      minX = range.start;
      maxX = range.end;
    }
    final extent = maxX - minX;
    double plotX(double x) =>
        plot.left + (extent == 0 ? 0.5 : (x - minX) / extent) * plot.width;
    double plotY(double membership) => plot.bottom - membership * plot.height;

    final gridPaint = Paint()
      ..color = scheme.outlineVariant
      ..strokeWidth = 1;
    final axisPaint = Paint()
      ..color = scheme.outline
      ..strokeWidth = 1.3;

    for (var i = 0; i <= 4; i++) {
      final y = plot.bottom - plot.height * i / 4;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
      _drawText(canvas, (i / 4).toStringAsFixed(2), Offset(2, y - 8),
          scheme.onSurfaceVariant, 10);
    }
    canvas.drawLine(
        Offset(plot.left, plot.top), Offset(plot.left, plot.bottom), axisPaint);
    canvas.drawLine(Offset(plot.left, plot.bottom),
        Offset(plot.right, plot.bottom), axisPaint);
    final divisions = (plot.width / 80).floor().clamp(1, 6);
    for (var i = 0; i <= divisions; i++) {
      final t = i / divisions;
      final x = plot.left + t * plot.width;
      final value = i == divisions ? maxX : minX + t * extent;
      canvas.drawLine(
          Offset(x, plot.bottom), Offset(x, plot.bottom + 4), axisPaint);
      _drawText(canvas, value.toStringAsPrecision(4),
          Offset(x, plot.bottom + 7), scheme.onSurfaceVariant, 10,
          centered: true, maxRight: size.width);
    }
    _drawText(canvas, 'x', Offset(plot.right - 8, plot.bottom + 18),
        scheme.onSurface, 11);

    final cutoff = minimumMembership;
    if (cutoff != null) {
      final y = plotY(cutoff);
      final guide = Paint()..color = scheme.tertiary;
      for (var x = plot.left; x < plot.right; x += 9) {
        canvas.drawLine(
            Offset(x, y), Offset((x + 5).clamp(x, plot.right), y), guide);
      }
    }
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = curves.length == 1 ? 2.3 : 1.2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.save();
    final clip = range == null
        ? plot.inflate(4)
        : Rect.fromLTRB(plot.left, plot.top - 4, plot.right, plot.bottom + 4);
    canvas.clipRect(cutoff == null
        ? clip
        : Rect.fromLTRB(clip.left, clip.top, clip.right, plotY(cutoff)));
    for (final curve in curves) {
      final points = curve.number.points;
      final path = Path();
      for (var i = 0; i < points.length; i++) {
        final point = points[i];
        final x = plotX(point.x);
        final y = plotY(point.membership);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      final color = curve.color ?? scheme.primary;
      linePaint.color =
          curve.color ?? (curves.length == 1 ? color : color.withAlpha(150));
      canvas.drawPath(path, linePaint);
    }
    canvas.restore();
    if (cutoff != null) {
      final marker = Paint();
      for (final curve in curves) {
        marker.color = curve.color ?? scheme.primary;
        for (final cut in curve.number.alphaCut(cutoff)) {
          if (cut.start == cut.end) {
            canvas.drawCircle(
                Offset(plotX(cut.start), plotY(cutoff)), 2.5, marker);
          }
        }
      }
    }
  }

  void _drawText(
      Canvas canvas, String text, Offset offset, Color color, double size,
      {bool centered = false, double maxRight = double.infinity}) {
    final painter = TextPainter(
      text:
          TextSpan(text: text, style: TextStyle(color: color, fontSize: size)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final x = centered
        ? (offset.dx - painter.width / 2)
            .clamp(0.0, (maxRight - painter.width).clamp(0.0, maxRight))
        : offset.dx;
    painter.paint(canvas, Offset(x, offset.dy));
    painter.dispose();
  }

  @override
  bool shouldRepaint(covariant _MembershipChartPainter oldDelegate) =>
      oldDelegate.curves != curves ||
      oldDelegate.scheme != scheme ||
      oldDelegate.minimumMembership != minimumMembership ||
      oldDelegate.xRange != xRange;
}
