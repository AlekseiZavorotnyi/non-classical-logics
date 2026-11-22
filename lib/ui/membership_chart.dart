import 'package:flutter/material.dart';

import 'package:fisher_core/fisher_core.dart';

class MembershipChart extends StatelessWidget {
  const MembershipChart({super.key, required this.points});

  final List<FuzzyPoint> points;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 240,
      width: double.infinity,
      child: CustomPaint(
          painter:
              _MembershipChartPainter(points, Theme.of(context).colorScheme)),
    );
  }
}

class _MembershipChartPainter extends CustomPainter {
  _MembershipChartPainter(this.points, this.scheme);

  final List<FuzzyPoint> points;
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

    final minX = points.first.x;
    final maxX = points.last.x;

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

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final x = plot.left + (point.x - minX) / (maxX - minX) * plot.width;
      final y = plot.bottom - point.membership * plot.height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final linePaint = Paint()
      ..color = scheme.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.3
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, linePaint);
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
      oldDelegate.points != points || oldDelegate.scheme != scheme;
}
