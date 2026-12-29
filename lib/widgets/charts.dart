/// Lightweight zero-dependency visual charts for Weather & Mandi Rates.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/citizen_apis.dart';

class WeatherForecastChart extends StatelessWidget {
  final List<WeatherDay> days;
  final Color accent;
  final Color textColor;
  final Color subTextColor;

  const WeatherForecastChart({
    super.key,
    required this.days,
    required this.accent,
    required this.textColor,
    required this.subTextColor,
  });

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 150,
      width: double.infinity,
      child: CustomPaint(
        painter: _WeatherChartPainter(
          days: days,
          accent: accent,
          textColor: textColor,
          subTextColor: subTextColor,
        ),
      ),
    );
  }
}

class _WeatherChartPainter extends CustomPainter {
  final List<WeatherDay> days;
  final Color accent;
  final Color textColor;
  final Color subTextColor;

  _WeatherChartPainter({
    required this.days,
    required this.accent,
    required this.textColor,
    required this.subTextColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final maxT = days.map((d) => d.maxTemp).reduce(math.max);
    final minT = days.map((d) => d.minTemp).reduce(math.min);
    final span = math.max(1.0, maxT - minT);

    const topPad = 24.0;
    const bottomPad = 28.0;
    const sidePad = 22.0;
    final chartW = size.width - sidePad * 2;
    final chartH = size.height - topPad - bottomPad;
    final step = days.length > 1 ? chartW / (days.length - 1) : 0.0;

    // 1. Rain probability soft bars
    final barPaint = Paint()..color = const Color(0xFF38BDF8).withValues(alpha: 0.28);
    for (var i = 0; i < days.length; i++) {
      final x = sidePad + i * step;
      final bh = (days[i].rainProb.clamp(0, 100) / 100.0) * (chartH * 0.45);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x - 10, topPad + chartH - bh, 20, bh),
        const Radius.circular(5),
      );
      canvas.drawRRect(rect, barPaint);
    }

    // 2. Max & Min temperature lines
    Offset pt(int i, double temp) {
      final x = sidePad + i * step;
      final y = topPad + chartH - ((temp - minT) / span) * chartH;
      return Offset(x, y);
    }

    final maxPath = Path();
    final minPath = Path();
    for (var i = 0; i < days.length; i++) {
      final pMax = pt(i, days[i].maxTemp);
      final pMin = pt(i, days[i].minTemp);
      if (i == 0) {
        maxPath.moveTo(pMax.dx, pMax.dy);
        minPath.moveTo(pMin.dx, pMin.dy);
      } else {
        maxPath.lineTo(pMax.dx, pMax.dy);
        minPath.lineTo(pMin.dx, pMin.dy);
      }
    }

    canvas.drawPath(
      maxPath,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );
    canvas.drawPath(
      minPath,
      Paint()
        ..color = const Color(0xFF93C5FD)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (var i = 0; i < days.length; i++) {
      final pMax = pt(i, days[i].maxTemp);
      final pMin = pt(i, days[i].minTemp);
      canvas.drawCircle(pMax, 3.8, Paint()..color = accent);
      canvas.drawCircle(pMin, 3.0, Paint()..color = const Color(0xFF93C5FD));

      // Max temp label
      tp.text = TextSpan(
        text: '${days[i].maxTemp.round()}°',
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: textColor),
      );
      tp.layout();
      tp.paint(canvas, Offset(pMax.dx - tp.width / 2, pMax.dy - 16));

      // Short date label
      final dParts = days[i].date.split('-');
      final shortDate = dParts.length == 3 ? '${dParts[2]}/${dParts[1]}' : days[i].date;
      tp.text = TextSpan(
        text: shortDate,
        style: TextStyle(fontSize: 10, color: subTextColor),
      );
      tp.layout();
      tp.paint(canvas, Offset(pMax.dx - tp.width / 2, size.height - 18));
    }
  }

  @override
  bool shouldRepaint(covariant _WeatherChartPainter oldDelegate) =>
      oldDelegate.days != days || oldDelegate.accent != accent;
}

class MandiPriceBar extends StatelessWidget {
  final int minPrice;
  final int modalPrice;
  final int maxPrice;
  final Color accent;
  final Color trackColor;

  const MandiPriceBar({
    super.key,
    required this.minPrice,
    required this.modalPrice,
    required this.maxPrice,
    required this.accent,
    required this.trackColor,
  });

  @override
  Widget build(BuildContext context) {
    final lo = math.min(minPrice, modalPrice).toDouble();
    final hi = math.max(maxPrice, modalPrice).toDouble();
    final range = math.max(1.0, hi - lo);
    final pos = ((modalPrice - lo) / range).clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (_, c) {
        final w = c.maxWidth;
        final markerX = (w - 10) * pos;
        return SizedBox(
          height: 10,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 4,
                width: w,
                decoration: BoxDecoration(
                  color: trackColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Positioned(
                left: markerX,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.2),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
