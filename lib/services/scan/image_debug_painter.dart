import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class Quad {
  final Offset p1;
  final Offset p2;
  final Offset p3;
  final Offset p4;
  const Quad(this.p1, this.p2, this.p3, this.p4);

  List<Offset> get points => [p1, p2, p3, p4];
}

class ImageDebugPainter extends CustomPainter {
  ImageDebugPainter({
    required this.image,
    required this.imageSize,
    required this.quad,
    required this.fit,
  });

  final ui.Image image;
  final Size imageSize; // original image logical size
  final Quad? quad;
  final BoxFit fit;

  @override
  void paint(Canvas canvas, Size size) {
    // Compute destination rect with BoxFit.contain
    final scale = mathMin(size.width / imageSize.width, size.height / imageSize.height);
    final dstW = imageSize.width * scale;
    final dstH = imageSize.height * scale;
    final dx = (size.width - dstW) / 2.0;
    final dy = (size.height - dstH) / 2.0;
    final dstRect = Rect.fromLTWH(dx, dy, dstW, dstH);

    paintImage(canvas: canvas, image: image, rect: dstRect, fit: BoxFit.contain, alignment: Alignment.center);

    if (quad != null) {
      // Map points from image coords to dst rect
      final sx = dstRect.width / imageSize.width;
      final sy = dstRect.height / imageSize.height;
      final tx = dstRect.left;
      final ty = dstRect.top;

      final points = quad!.points
          .map((p) => Offset(tx + p.dx * sx, ty + p.dy * sy))
          .toList(growable: false);

      final linePaint = Paint()
        ..color = Colors.redAccent
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;

      final path = Path()
        ..moveTo(points[0].dx, points[0].dy)
        ..lineTo(points[1].dx, points[1].dy)
        ..lineTo(points[2].dx, points[2].dy)
        ..lineTo(points[3].dx, points[3].dy)
        ..close();
      canvas.drawPath(path, linePaint);

      final dotPaint = Paint()..color = Colors.yellowAccent;
      for (final p in points) {
        canvas.drawCircle(p, 3.5, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;

  // Simple min function (avoids importing dart:math here)
}

double mathMin(double a, double b) => a < b ? a : b;
double mathMax(double a, double b) => a > b ? a : b;

class _FittedSizes {
  const _FittedSizes(this.source, this.destination);
  final Size source;
  final Size destination;
}
