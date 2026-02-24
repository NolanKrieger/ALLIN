import 'package:flutter/material.dart';

// ============================================================================
// CHIP GRAPH PAINTER
// ============================================================================

class ChipGraphPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Sample data points (normalized 0-1)
    final dataPoints = [0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5]; // All at 50% for new player

    final paint = Paint()
      ..color = const Color(0xFF4CAF50)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [const Color(0xFF4CAF50).withValues(alpha: 0.3), const Color(0xFF4CAF50).withValues(alpha: 0.0)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final path = Path();
    final fillPath = Path();
    final stepWidth = size.width / (dataPoints.length - 1);

    // Start the path
    final firstY = size.height * (1 - dataPoints[0]);
    path.moveTo(0, firstY);
    fillPath.moveTo(0, size.height);
    fillPath.lineTo(0, firstY);

    // Draw the line and fill
    for (int i = 1; i < dataPoints.length; i++) {
      final x = stepWidth * i;
      final y = size.height * (1 - dataPoints[i]);
      path.lineTo(x, y);
      fillPath.lineTo(x, y);
    }

    // Complete the fill path
    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    // Draw fill first, then line
    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(path, paint);

    // Draw dots at each point
    final dotPaint = Paint()
      ..color = const Color(0xFF4CAF50)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < dataPoints.length; i++) {
      final x = stepWidth * i;
      final y = size.height * (1 - dataPoints[i]);
      canvas.drawCircle(Offset(x, y), 4, dotPaint);
      canvas.drawCircle(
        Offset(x, y),
        6,
        Paint()
          ..color = const Color(0xFF4CAF50).withValues(alpha: 0.3)
          ..style = PaintingStyle.fill,
      );
    }

    // Draw baseline
    final baselinePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.1)
      ..strokeWidth = 1;

    canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), baselinePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ============================================================================
// ADVANCED CHIP GRAPH PAINTER - Smooth Bezier Curves with Glow
// ============================================================================

class AdvancedChipGraphPainter extends CustomPainter {
  final List<double> dataPoints;

  AdvancedChipGraphPainter({List<double>? data})
      : dataPoints = (data != null && data.length >= 2) ? data : [0.5, 0.5];

  @override
  void paint(Canvas canvas, Size size) {
    final stepWidth = size.width / (dataPoints.length - 1);

    // Create gradient for the line
    final lineGradient = LinearGradient(
      colors: [
        const Color(0xFF6366F1),
        const Color(0xFF8B5CF6),
        const Color(0xFF10B981),
      ],
    ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    // Grid lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 1;

    for (int i = 1; i < 4; i++) {
      final y = size.height * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Build smooth bezier path
    final path = Path();
    final fillPath = Path();

    // Calculate points
    final points = <Offset>[];
    for (int i = 0; i < dataPoints.length; i++) {
      final x = stepWidth * i;
      final y = size.height * (1 - dataPoints[i]);
      points.add(Offset(x, y));
    }

    // Start paths
    path.moveTo(points[0].dx, points[0].dy);
    fillPath.moveTo(0, size.height);
    fillPath.lineTo(points[0].dx, points[0].dy);

    // Draw smooth curves using cubic bezier
    for (int i = 0; i < points.length - 1; i++) {
      final current = points[i];
      final next = points[i + 1];
      final controlX = (current.dx + next.dx) / 2;

      path.cubicTo(controlX, current.dy, controlX, next.dy, next.dx, next.dy);
      fillPath.cubicTo(controlX, current.dy, controlX, next.dy, next.dx, next.dy);
    }

    // Complete fill path
    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    // Draw gradient fill
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF6366F1).withValues(alpha: 0.25),
          const Color(0xFF8B5CF6).withValues(alpha: 0.1),
          const Color(0xFF8B5CF6).withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(fillPath, fillPaint);

    // Draw glow effect
    final glowPaint = Paint()
      ..shader = lineGradient
      ..strokeWidth = 8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawPath(path, glowPaint);

    // Draw main line
    final linePaint = Paint()
      ..shader = lineGradient
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, linePaint);

    // Draw dots at data points
    for (int i = 0; i < points.length; i++) {
      final point = points[i];

      // Outer glow
      canvas.drawCircle(
        point,
        8,
        Paint()
          ..color = const Color(0xFF6366F1).withValues(alpha: 0.3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );

      // White ring
      canvas.drawCircle(
        point,
        5,
        Paint()
          ..color = const Color(0xFF1A1A1A)
          ..style = PaintingStyle.fill,
      );

      // Colored center
      canvas.drawCircle(
        point,
        3,
        Paint()
          ..color = i == points.length - 1 ? const Color(0xFF10B981) : const Color(0xFF6366F1)
          ..style = PaintingStyle.fill,
      );
    }
  }

  @override
  bool shouldRepaint(covariant AdvancedChipGraphPainter oldDelegate) {
    return oldDelegate.dataPoints != dataPoints;
  }
}

// ============================================================================
// ELO GRAPH PAINTER
// ============================================================================

class EloGraphPainter extends CustomPainter {
  final List<double> dataPoints;

  EloGraphPainter({List<double>? data})
      : dataPoints = (data != null && data.length >= 2) ? data : [0.5, 0.5];

  @override
  void paint(Canvas canvas, Size size) {

    final stepWidth = size.width / (dataPoints.length - 1);

    // Create gradient for the line (amber/gold for ranked)
    final lineGradient = LinearGradient(
      colors: [
        const Color(0xFFF59E0B),
        const Color(0xFFEAB308),
        const Color(0xFFFBBF24),
      ],
    ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    // Grid lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 1;

    for (int i = 1; i < 4; i++) {
      final y = size.height * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Build smooth bezier path
    final path = Path();
    final fillPath = Path();

    // Calculate points
    final points = <Offset>[];
    for (int i = 0; i < dataPoints.length; i++) {
      final x = stepWidth * i;
      final y = size.height * (1 - dataPoints[i]);
      points.add(Offset(x, y));
    }

    // Start paths
    path.moveTo(points[0].dx, points[0].dy);
    fillPath.moveTo(0, size.height);
    fillPath.lineTo(points[0].dx, points[0].dy);

    // Draw smooth curves using cubic bezier
    for (int i = 0; i < points.length - 1; i++) {
      final current = points[i];
      final next = points[i + 1];
      final controlX = (current.dx + next.dx) / 2;

      path.cubicTo(controlX, current.dy, controlX, next.dy, next.dx, next.dy);
      fillPath.cubicTo(controlX, current.dy, controlX, next.dy, next.dx, next.dy);
    }

    // Complete fill path
    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    // Draw gradient fill
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFFF59E0B).withValues(alpha: 0.25),
          const Color(0xFFEAB308).withValues(alpha: 0.1),
          const Color(0xFFEAB308).withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(fillPath, fillPaint);

    // Draw glow effect
    final glowPaint = Paint()
      ..shader = lineGradient
      ..strokeWidth = 8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawPath(path, glowPaint);

    // Draw main line
    final linePaint = Paint()
      ..shader = lineGradient
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, linePaint);

    // Draw dots at data points
    for (int i = 0; i < points.length; i++) {
      final point = points[i];

      // Outer glow
      canvas.drawCircle(
        point,
        8,
        Paint()
          ..color = const Color(0xFFF59E0B).withValues(alpha: 0.3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );

      // Dark ring
      canvas.drawCircle(
        point,
        5,
        Paint()
          ..color = const Color(0xFF1A1A1A)
          ..style = PaintingStyle.fill,
      );

      // Colored center
      canvas.drawCircle(
        point,
        3,
        Paint()
          ..color = i == points.length - 1 ? const Color(0xFFFBBF24) : const Color(0xFFF59E0B)
          ..style = PaintingStyle.fill,
      );
    }
  }

  @override
  bool shouldRepaint(covariant EloGraphPainter oldDelegate) {
    return oldDelegate.dataPoints != dataPoints;
  }
}

// ============================================================================
// WIN/LOSS DONUT CHART PAINTER
// ============================================================================

class WinLossDonutPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;
    final strokeWidth = 12.0;

    // Win percentage (68% wins)
    const winPercentage = 0.68;
    const lossPercentage = 1 - winPercentage;

    final rect = Rect.fromCircle(center: center, radius: radius);

    // Background track
    final trackPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    // Loss arc (draw first, underneath)
    final lossPaint = Paint()
      ..color = const Color(0xFFEF4444)
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const startAngle = -1.5708; // -90 degrees in radians (top)
    final winSweep = 2 * 3.14159 * winPercentage;
    final lossSweep = 2 * 3.14159 * lossPercentage;

    // Draw loss arc
    canvas.drawArc(rect, startAngle + winSweep, lossSweep, false, lossPaint);

    // Win arc with gradient
    final winPaint = Paint()
      ..shader = SweepGradient(
        startAngle: startAngle,
        endAngle: startAngle + winSweep,
        colors: const [
          Color(0xFF10B981),
          Color(0xFF34D399),
        ],
      ).createShader(rect)
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, startAngle, winSweep, false, winPaint);

    // Glow effect on win arc
    final glowPaint = Paint()
      ..color = const Color(0xFF10B981).withValues(alpha: 0.3)
      ..strokeWidth = strokeWidth + 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawArc(rect, startAngle, winSweep, false, glowPaint);

    // Center text
    final textPainter = TextPainter(
      text: const TextSpan(
        text: '68%',
        style: TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(center.dx - textPainter.width / 2, center.dy - textPainter.height / 2 - 4),
    );

    // Sub text
    final subTextPainter = TextPainter(
      text: TextSpan(
        text: 'wins',
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.4),
          fontSize: 10,
          fontWeight: FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    subTextPainter.layout();
    subTextPainter.paint(
      canvas,
      Offset(center.dx - subTextPainter.width / 2, center.dy + 6),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
