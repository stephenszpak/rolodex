import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset;
import 'package:image/image.dart' as img;
import 'image_debug_painter.dart';

class DetectionDebug {
  final img.Image? grayscale;
  final img.Image? edges;
  final img.Image? binary;
  const DetectionDebug({this.grayscale, this.edges, this.binary});
}

class DetectionResult {
  final Quad? quad;
  final DetectionDebug debug;
  const DetectionResult(this.quad, this.debug);
}

class CardDetector {
  static const double minAreaFrac = 0.15; // 15%
  static const double targetAspect = 0.714; // 2.5/3.5 ≈ 0.714
  static const double aspectTolerance = 0.25; // generous v0

  static Future<DetectionResult> detectCardQuad(img.Image input, {bool returnDebug = true}) async {
    // Downscale for speed
    final maxDim = 640.0;
    final scale = math.min(maxDim / input.width, maxDim / input.height);
    final resized = img.copyResize(input, width: scale < 1.0 ? (input.width * scale).round() : input.width);

    final gray = _toGrayscale(resized);
    final edges = _sobel(gray);
    final bin = _thresholdOtsu(edges);
    final comps = _connectedComponents(bin);

    Quad? best;
    double bestScore = -1;
    final imgArea = gray.width * gray.height;

    for (final comp in comps) {
      if (comp.pixels.length < imgArea * minAreaFrac) continue;
      final hull = _convexHull(comp.pixels);
      if (hull.length < 4) continue;
      final quad = _quadFromHull(hull);
      if (quad == null) continue;
      final area = _quadArea(quad);
      final ar = _aspectRatio(quad);
      final arScore = 1.0 - ( (ar - targetAspect).abs() / targetAspect );
      final score = area * math.max(0.0, arScore);
      if (score > bestScore) {
        bestScore = score;
        best = quad;
      }
    }

    // Scale back to original image coordinates
    if (best != null && scale < 1.0) {
      final inv = 1 / scale;
      best = Quad(
        Offset(best.p1.dx * inv, best.p1.dy * inv),
        Offset(best.p2.dx * inv, best.p2.dy * inv),
        Offset(best.p3.dx * inv, best.p3.dy * inv),
        Offset(best.p4.dx * inv, best.p4.dy * inv),
      );
    }
    return DetectionResult(best, DetectionDebug(
      grayscale: returnDebug ? gray : null,
      edges: returnDebug ? edges : null,
      binary: returnDebug ? bin : null,
    ));
  }

  static img.Image _toGrayscale(img.Image src) {
    final out = img.Image(width: src.width, height: src.height);
    for (int y = 0; y < src.height; y++) {
      for (int x = 0; x < src.width; x++) {
        final p = src.getPixel(x, y);
        final r = p.r, g = p.g, b = p.b;
        final l = (0.299 * r + 0.587 * g + 0.114 * b).round();
        out.setPixelRgba(x, y, l, l, l, 255);
      }
    }
    return out;
  }

  static img.Image _sobel(img.Image gray) {
    final w = gray.width, h = gray.height;
    final out = img.Image(width: w, height: h);
    int lum(int x, int y) => gray.getPixel(x, y).r.toInt();
    for (int y = 1; y < h - 1; y++) {
      for (int x = 1; x < w - 1; x++) {
        final gx = -lum(x - 1, y - 1) - 2 * lum(x - 1, y) - lum(x - 1, y + 1)
            + lum(x + 1, y - 1) + 2 * lum(x + 1, y) + lum(x + 1, y + 1);
        final gy = -lum(x - 1, y - 1) - 2 * lum(x, y - 1) - lum(x + 1, y - 1)
            + lum(x - 1, y + 1) + 2 * lum(x, y + 1) + lum(x + 1, y + 1);
        final mag = (math.sqrt((gx * gx + gy * gy).toDouble()) / 4).clamp(0, 255).round();
        out.setPixelRgba(x, y, mag, mag, mag, 255);
      }
    }
    return out;
  }

  static img.Image _thresholdOtsu(img.Image edges) {
    final hist = List<int>.filled(256, 0);
    for (int y = 0; y < edges.height; y++) {
      for (int x = 0; x < edges.width; x++) {
        final rr = edges.getPixel(x, y).r.toInt();
        hist[rr]++;
      }
    }
    int total = edges.width * edges.height;
    double sum = 0.0;
    for (int i = 0; i < 256; i++) sum += i * hist[i];
    double sumB = 0.0;
    int wB = 0;
    int wF = 0;
    double maxVar = 0.0;
    int threshold = 128;
    for (int t = 0; t < 256; t++) {
      wB += hist[t];
      if (wB == 0) continue;
      wF = total - wB;
      if (wF == 0) break;
      sumB += t * hist[t];
      final mB = sumB / wB;
      final mF = (sum - sumB) / wF;
      final varBetween = wB * wF * (mB - mF) * (mB - mF);
      if (varBetween > maxVar) {
        maxVar = varBetween;
        threshold = t;
      }
    }
    final out = img.Image(width: edges.width, height: edges.height);
    for (int y = 0; y < edges.height; y++) {
      for (int x = 0; x < edges.width; x++) {
        final v = edges.getPixel(x, y).r;
        final b = v > threshold ? 255 : 0;
        out.setPixelRgba(x, y, b, b, b, 255);
      }
    }
    return out;
  }

  static List<_Component> _connectedComponents(img.Image bin) {
    final w = bin.width, h = bin.height;
    final visited = List<bool>.filled(w * h, false);
    final comps = <_Component>[];
    int idx(int x, int y) => y * w + x;
    bool isOn(int x, int y) => bin.getPixel(x, y).r > 0;
    final dirs = const [Offset(1, 0), Offset(-1, 0), Offset(0, 1), Offset(0, -1)];
    for (int y = 1; y < h - 1; y++) {
      for (int x = 1; x < w - 1; x++) {
        if (visited[idx(x, y)] || !isOn(x, y)) continue;
        final queue = <Offset>[Offset(x.toDouble(), y.toDouble())];
        visited[idx(x, y)] = true;
        final pixels = <Offset>[];
        while (queue.isNotEmpty) {
          final p = queue.removeLast();
          pixels.add(p);
          for (final d in dirs) {
            final nx = p.dx.toInt() + d.dx.toInt();
            final ny = p.dy.toInt() + d.dy.toInt();
            if (nx <= 0 || ny <= 0 || nx >= w - 1 || ny >= h - 1) continue;
            final id = idx(nx, ny);
            if (!visited[id] && isOn(nx, ny)) {
              visited[id] = true;
              queue.add(Offset(nx.toDouble(), ny.toDouble()));
            }
          }
        }
        comps.add(_Component(pixels));
      }
    }
    // Sort largest first
    comps.sort((a, b) => b.pixels.length.compareTo(a.pixels.length));
    return comps;
  }

  static List<Offset> _convexHull(List<Offset> pts) {
    // Monotone chain
    pts.sort((a, b) => a.dx == b.dx ? a.dy.compareTo(b.dy) : a.dx.compareTo(b.dx));
    List<Offset> lower = [];
    for (final p in pts) {
      while (lower.length >= 2 && _cross(lower[lower.length - 2], lower[lower.length - 1], p) <= 0) {
        lower.removeLast();
      }
      lower.add(p);
    }
    List<Offset> upper = [];
    for (final p in pts.reversed) {
      while (upper.length >= 2 && _cross(upper[upper.length - 2], upper[upper.length - 1], p) <= 0) {
        upper.removeLast();
      }
      upper.add(p);
    }
    lower.removeLast();
    upper.removeLast();
    return [...lower, ...upper];
  }

  static double _cross(Offset a, Offset b, Offset c) {
    return (b.dx - a.dx) * (c.dy - a.dy) - (b.dy - a.dy) * (c.dx - a.dx);
  }

  static Quad? _quadFromHull(List<Offset> hull) {
    if (hull.length < 4) return null;
    // Approximate by selecting 4 extreme points around centroid
    final cx = hull.fold<double>(0, (s, p) => s + p.dx) / hull.length;
    final cy = hull.fold<double>(0, (s, p) => s + p.dy) / hull.length;
    final grouped = List<List<Offset>>.generate(4, (_) => []);
    for (final p in hull) {
      final angle = math.atan2(p.dy - cy, p.dx - cx);
      // Map angle to quadrant index
      int q = ((angle + math.pi) / (math.pi / 2)).floor() % 4; // 0..3
      grouped[q].add(p);
    }
    if (grouped.any((g) => g.isEmpty)) return null;
    Offset select(List<Offset> g, bool maxSum) {
      // pick point furthest in that quadrant by distance from centroid
      g.sort((a, b) => ((a.dx - cx) * (a.dx - cx) + (a.dy - cy) * (a.dy - cy))
          .compareTo((b.dx - cx) * (b.dx - cx) + (b.dy - cy) * (b.dy - cy)));
      return g.last;
    }
    final tl = select(grouped[0], true);
    final tr = select(grouped[1], true);
    final br = select(grouped[2], true);
    final bl = select(grouped[3], true);
    return Quad(tl, tr, br, bl);
  }

  static double _quadArea(Quad q) {
    double polyArea(List<Offset> pts) {
      double s = 0;
      for (int i = 0; i < pts.length; i++) {
        final a = pts[i];
        final b = pts[(i + 1) % pts.length];
        s += a.dx * b.dy - a.dy * b.dx;
      }
      return s.abs() / 2.0;
    }
    return polyArea([q.p1, q.p2, q.p3, q.p4]);
  }

  static double _aspectRatio(Quad q) {
    double dist(Offset a, Offset b) => math.sqrt(math.pow(a.dx - b.dx, 2) + math.pow(a.dy - b.dy, 2));
    final w = (dist(q.p1, q.p2) + dist(q.p4, q.p3)) / 2.0;
    final h = (dist(q.p2, q.p3) + dist(q.p1, q.p4)) / 2.0;
    if (h == 0) return 0.0;
    return w / h;
  }
}

class _Component {
  final List<Offset> pixels;
  _Component(this.pixels);
}
