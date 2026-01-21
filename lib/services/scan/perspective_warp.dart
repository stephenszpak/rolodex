import 'dart:math' as math;
import 'package:image/image.dart' as img;
import 'image_debug_painter.dart';

class PerspectiveWarp {
  // Orders points into TL, TR, BR, BL
  static Quad orderQuad(Quad q) {
    final pts = [q.p1, q.p2, q.p3, q.p4];
    pts.sort((a, b) => (a.dx + a.dy).compareTo(b.dx + b.dy));
    final tl = pts[0];
    final br = pts[3];
    final rem = [pts[1], pts[2]];
    rem.sort((a, b) => (a.dx - a.dy).compareTo(b.dx - b.dy));
    final tr = rem[1];
    final bl = rem[0];
    return Quad(tl, tr, br, bl);
  }

  // Computes 3x3 homography from four source points to destination rectangle (0,0)-(w,h)
  static List<double> _computeHomography(Quad src, int w, int h) {
    final tl = src.p1; // (0,0)
    final tr = src.p2; // (w,0)
    final br = src.p3; // (w,h)
    final bl = src.p4; // (0,h)
    final x0 = tl.dx, y0 = tl.dy;
    final x1 = tr.dx, y1 = tr.dy;
    final x2 = br.dx, y2 = br.dy;
    final x3 = bl.dx, y3 = bl.dy;

    final u0 = 0.0, v0 = 0.0;
    final u1 = (w - 1).toDouble(), v1 = 0.0;
    final u2 = (w - 1).toDouble(), v2 = (h - 1).toDouble();
    final u3 = 0.0, v3 = (h - 1).toDouble();

    // Solve Ah = b for h (8 unknowns, h9 = 1)
    final A = <List<double>>[
      [x0, y0, 1.0, 0.0, 0.0, 0.0, -u0 * x0, -u0 * y0],
      [0.0, 0.0, 0.0, x0, y0, 1.0, -v0 * x0, -v0 * y0],
      [x1, y1, 1.0, 0.0, 0.0, 0.0, -u1 * x1, -u1 * y1],
      [0.0, 0.0, 0.0, x1, y1, 1.0, -v1 * x1, -v1 * y1],
      [x2, y2, 1.0, 0.0, 0.0, 0.0, -u2 * x2, -u2 * y2],
      [0.0, 0.0, 0.0, x2, y2, 1.0, -v2 * x2, -v2 * y2],
      [x3, y3, 1.0, 0.0, 0.0, 0.0, -u3 * x3, -u3 * y3],
      [0.0, 0.0, 0.0, x3, y3, 1.0, -v3 * x3, -v3 * y3],
    ];
    final b = <double>[u0, v0, u1, v1, u2, v2, u3, v3];
    final hVec = _gaussSolve(A, b);
    return [
      hVec[0], hVec[1], hVec[2],
      hVec[3], hVec[4], hVec[5],
      hVec[6], hVec[7], 1.0,
    ];
  }

  static List<double> _gaussSolve(List<List<double>> A, List<double> b) {
    final n = b.length;
    // Augmented matrix
    for (int i = 0; i < n; i++) {
      A[i] = [...A[i], b[i]];
    }
    // Forward elimination
    for (int i = 0; i < n; i++) {
      // Pivot
      int maxRow = i;
      for (int k = i + 1; k < n; k++) {
        if (A[k][i].abs() > A[maxRow][i].abs()) maxRow = k;
      }
      final temp = A[i];
      A[i] = A[maxRow];
      A[maxRow] = temp;
      final pivot = A[i][i];
      if (pivot.abs() < 1e-8) continue;
      for (int j = i; j <= n; j++) {
        A[i][j] /= pivot;
      }
      for (int k = 0; k < n; k++) {
        if (k == i) continue;
        final factor = A[k][i];
        for (int j = i; j <= n; j++) {
          A[k][j] -= factor * A[i][j];
        }
      }
    }
    return [for (int i = 0; i < n; i++) A[i][n]];
  }

  static img.Image warp(img.Image src, Quad quad, {int outWidth = 750, int outHeight = 1050}) {
    // Ensure ordered quad
    final oq = orderQuad(quad);
    final H = _computeHomography(oq, outWidth, outHeight);
    // Inverse homography for sampling
    final inv = _invert3x3(H);
    final out = img.Image(width: outWidth, height: outHeight);
    for (int y = 0; y < outHeight; y++) {
      for (int x = 0; x < outWidth; x++) {
        final sx = inv[0] * x + inv[1] * y + inv[2];
        final sy = inv[3] * x + inv[4] * y + inv[5];
        final sw = inv[6] * x + inv[7] * y + inv[8];
        final px = sx / sw;
        final py = sy / sw;
        final c = _bilinearSampleRgba(src, px, py);
        out.setPixelRgba(x, y, c[0], c[1], c[2], c[3]);
      }
    }
    return out;
  }

  static List<int> _bilinearSampleRgba(img.Image src, double x, double y) {
    final xi = x.floor();
    final yi = y.floor();
    final xf = x - xi;
    final yf = y - yi;
    int clampX(int v) => v.clamp(0, src.width - 1);
    int clampY(int v) => v.clamp(0, src.height - 1);
    final x0 = clampX(xi);
    final x1 = clampX(xi + 1);
    final y0 = clampY(yi);
    final y1 = clampY(yi + 1);
    final c00 = src.getPixel(x0, y0);
    final c10 = src.getPixel(x1, y0);
    final c01 = src.getPixel(x0, y1);
    final c11 = src.getPixel(x1, y1);
    int lerpInt(int a, int b, double t) => (a + (b - a) * t).round();
    int blend(int a0, int a1, double t) => lerpInt(a0, a1, t);
    final r0 = blend(c00.r.toInt(), c10.r.toInt(), xf);
    final g0 = blend(c00.g.toInt(), c10.g.toInt(), xf);
    final b0 = blend(c00.b.toInt(), c10.b.toInt(), xf);
    final a0 = blend(c00.a.toInt(), c10.a.toInt(), xf);
    final r1 = blend(c01.r.toInt(), c11.r.toInt(), xf);
    final g1 = blend(c01.g.toInt(), c11.g.toInt(), xf);
    final b1 = blend(c01.b.toInt(), c11.b.toInt(), xf);
    final a1 = blend(c01.a.toInt(), c11.a.toInt(), xf);
    final r = blend(r0, r1, yf);
    final g = blend(g0, g1, yf);
    final b = blend(b0, b1, yf);
    final a = blend(a0, a1, yf);
    return [r, g, b, a];
  }

  static List<double> _invert3x3(List<double> m) {
    final a = m[0], b = m[1], c = m[2];
    final d = m[3], e = m[4], f = m[5];
    final g = m[6], h = m[7], i = m[8];
    final A = (e * i - f * h);
    final B = -(d * i - f * g);
    final C = (d * h - e * g);
    final D = -(b * i - c * h);
    final E = (a * i - c * g);
    final F = -(a * h - b * g);
    final G = (b * f - c * e);
    final H = -(a * f - c * d);
    final I = (a * e - b * d);
    final det = a * A + b * B + c * C;
    final invDet = 1.0 / det;
    return [
      A * invDet, D * invDet, G * invDet,
      B * invDet, E * invDet, H * invDet,
      C * invDet, F * invDet, I * invDet,
    ];
  }
}
