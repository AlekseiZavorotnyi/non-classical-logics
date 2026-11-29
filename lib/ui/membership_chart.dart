import 'package:flutter/material.dart';

import 'package:fisher_core/fisher_core.dart';

class MembershipCurve {
  const MembershipCurve(this.points, {this.color});

  final List<FuzzyPoint> points;
  final Color? color;
}

class MembershipChart extends StatelessWidget {
  MembershipChart({super.key, required List<FuzzyPoint> points})
      : curves = [MembershipCurve(points)];

  const MembershipChart.clustered({super.key, required this.curves});

  final List<MembershipCurve> curves;

  @override
  Widget build(BuildContext context) {
    if (curves.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 240,
      width: double.infinity,
      child: CustomPaint(
          painter:
              _MembershipChartPainter(curves, Theme.of(context).colorScheme)),
    );
  }
}

class _MembershipChartPainter extends CustomPainter {
  _MembershipChartPainter(this.curves, this.scheme);

  final List<MembershipCurve> curves;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 48.0;
    const right = 16.0;
    const top = 14.0;
    const bottom = 32.0;
    final plot =
        Rect.fromLTRB(left, top, size.width - right, size.height - bottom);
    if (plot.width <= 1 || plot.height <= 1) return;

    var minX = curves.first.points.first.x;
    var maxX = curves.first.points.last.x;
    for (final curve in curves.skip(1)) {
      if (curve.points.first.x < minX) minX = curve.points.first.x;
      if (curve.points.last.x > maxX) maxX = curve.points.last.x;
    }
    final extent = maxX - minX;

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
    _drawText(canvas, minX.toStringAsPrecision(4),
        Offset(plot.left - 4, plot.bottom + 7), scheme.onSurfaceVariant, 10);
    _drawText(canvas, maxX.toStringAsPrecision(4),
        Offset(plot.right - 32, plot.bottom + 7), scheme.onSurfaceVariant, 10);
    _drawText(canvas, 'x', Offset(plot.right - 8, plot.bottom + 18),
        scheme.onSurface, 11);

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = curves.length == 1 ? 2.3 : 1.2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.clipRect(plot.inflate(1.5));
    for (final curve in curves) {
      final path = Path();
      for (var i = 0; i < curve.points.length; i++) {
        final point = curve.points[i];
        final fraction = extent == 0 ? 0.5 : (point.x - minX) / extent;
        final x = plot.left + fraction * plot.width;
        final y = plot.bottom - point.membership * plot.height;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      final color = curve.color ?? scheme.primary;
      linePaint.color = curves.length == 1 ? color : color.withAlpha(150);
      canvas.drawPath(path, linePaint);
    }
    canvas.restore();
  }

  void _drawText(
      Canvas canvas, String text, Offset offset, Color color, double size) {
    final painter = TextPainter(
      text:
          TextSpan(text: text, style: TextStyle(color: color, fontSize: size)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    painter.paint(canvas, offset);
    painter.dispose();
  }

  @override
  bool shouldRepaint(covariant _MembershipChartPainter oldDelegate) =>
      oldDelegate.curves != curves || oldDelegate.scheme != scheme;
}
