import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

/// Visual role of a shape. The painter maps each role to a stroke style so
/// templates stay pure data (no colors / widths baked in).
enum ShapeRole {
  /// Thin solid helper lines (thirds grid, phi grid...).
  grid,

  /// Dashed structural guides (diagonals, triangles, leading lines...).
  guide,

  /// Dashed box/ellipse telling the user where to place the main subject.
  subject,
}

/// A shape expressed in **normalized frame coordinates**: (0,0) is the
/// top-left of the visible capture frame, (1,1) is the bottom-right.
/// Keeping coordinates normalized makes templates resolution- and
/// aspect-independent and lets an AI model emit them directly.
sealed class OverlayShape {
  const OverlayShape(this.role);

  final ShapeRole role;

  /// Returns a copy mirrored horizontally and/or vertically.
  OverlayShape mirrored({bool horizontal = false, bool vertical = false});

  /// All normalized points this shape touches (used for validation/tests).
  Iterable<Offset> get points;
}

Offset _mirror(Offset p, bool h, bool v) => Offset(h ? 1 - p.dx : p.dx, v ? 1 - p.dy : p.dy);

Rect _mirrorRect(Rect r, bool h, bool v) =>
    Rect.fromPoints(_mirror(r.topLeft, h, v), _mirror(r.bottomRight, h, v));

class LineShape extends OverlayShape {
  const LineShape(this.from, this.to, {ShapeRole role = ShapeRole.grid}) : super(role);

  final Offset from;
  final Offset to;

  @override
  LineShape mirrored({bool horizontal = false, bool vertical = false}) =>
      LineShape(_mirror(from, horizontal, vertical), _mirror(to, horizontal, vertical), role: role);

  @override
  Iterable<Offset> get points => [from, to];
}

class PolylineShape extends OverlayShape {
  const PolylineShape(this.vertices, {this.closed = false, ShapeRole role = ShapeRole.guide})
      : super(role);

  final List<Offset> vertices;
  final bool closed;

  @override
  PolylineShape mirrored({bool horizontal = false, bool vertical = false}) => PolylineShape(
        [for (final p in vertices) _mirror(p, horizontal, vertical)],
        closed: closed,
        role: role,
      );

  @override
  Iterable<Offset> get points => vertices;
}

class RectShape extends OverlayShape {
  const RectShape(this.rect, {ShapeRole role = ShapeRole.subject}) : super(role);

  final Rect rect;

  @override
  RectShape mirrored({bool horizontal = false, bool vertical = false}) =>
      RectShape(_mirrorRect(rect, horizontal, vertical), role: role);

  @override
  Iterable<Offset> get points => [rect.topLeft, rect.bottomRight];
}

class EllipseShape extends OverlayShape {
  const EllipseShape(this.rect, {ShapeRole role = ShapeRole.subject}) : super(role);

  final Rect rect;

  @override
  EllipseShape mirrored({bool horizontal = false, bool vertical = false}) =>
      EllipseShape(_mirrorRect(rect, horizontal, vertical), role: role);

  @override
  Iterable<Offset> get points => [rect.topLeft, rect.bottomRight];
}

/// True **logarithmic** golden spiral (radius shrinks by φ every 90°) plus the
/// dividing lines of the Fibonacci squares.
///
/// Unlike other shapes, its coordinates are normalized to a *golden box*
/// (portrait rectangle, width:height = 1:φ). The painter fits that box into
/// the frame with a **uniform** scale (contain, centered) and transposes it to
/// a landscape golden box on landscape frames, so the spiral is never
/// stretched whatever the capture aspect or orientation. Mirroring is kept as
/// flags applied in frame space after the transposition.
class SpiralShape extends OverlayShape {
  SpiralShape({int quarterTurns = 12, ShapeRole role = ShapeRole.guide})
      : this._(_buildSpiral(quarterTurns), _buildSquares(9), _toBox(_pole()), quarterTurns, false, false, role);

  const SpiralShape._(
    this.vertices,
    this.squareLines,
    this.eye,
    this.quarterTurns,
    this.mirrorH,
    this.mirrorV,
    ShapeRole role,
  ) : super(role);

  static const double phi = 1.6180339887498949;

  final int quarterTurns;

  /// Spiral polyline, portrait golden-box coordinates.
  final List<Offset> vertices;

  /// Fibonacci square dividers, golden-box coordinates, drawn as [ShapeRole.grid].
  final List<LineShape> squareLines;

  final bool mirrorH;
  final bool mirrorV;

  /// Spiral eye (exact pole), portrait golden-box coordinates.
  final Offset eye;

  @override
  SpiralShape mirrored({bool horizontal = false, bool vertical = false}) =>
      SpiralShape._(vertices, squareLines, eye, quarterTurns, mirrorH != horizontal, mirrorV != vertical, role);

  @override
  Iterable<Offset> get points => vertices;

  /// Golden box (in pixels) fitted inside a [width] x [height] frame.
  /// `transposed` is true on landscape frames.
  static ({Rect box, bool transposed}) fitBox(double width, double height) {
    final landscape = width > height;
    final aspect = landscape ? phi : 1 / phi; // box width / height
    final Rect box;
    if (width / height > aspect) {
      final w = height * aspect;
      box = Rect.fromLTWH((width - w) / 2, 0, w, height);
    } else {
      final h = width / aspect;
      box = Rect.fromLTWH(0, (height - h) / 2, width, h);
    }
    return (box: box, transposed: landscape);
  }

  /// Maps a golden-box point to frame pixels, honoring transposition + mirror flags.
  Offset toFrame(Offset p, Rect box, bool transposed) {
    var u = transposed ? p.dy : p.dx;
    var v = transposed ? p.dx : p.dy;
    if (mirrorH) u = 1 - u;
    if (mirrorV) v = 1 - v;
    return Offset(box.left + u * box.width, box.top + v * box.height);
  }

  // Construction happens in a landscape golden rectangle (φ x 1, y down)
  // whose first square is cut on the left; results are transposed to portrait.

  static Offset _pole() {
    var r = const Rect.fromLTWH(0, 0, phi, 1);
    _subdivide(60, (_, __) {}, onRest: (rest) => r = rest);
    return r.center;
  }

  static List<Offset> _buildSpiral(int quarterTurns) {
    const samplesPerQuarter = 32;
    final pole = _pole();
    const start = Offset(0, 1); // bottom-left corner of the landscape rect
    final r0 = (start - pole).distance;
    final theta0 = math.atan2(start.dy - pole.dy, start.dx - pole.dx);
    final pts = <Offset>[];
    for (var i = 0; i <= quarterTurns * samplesPerQuarter; i++) {
      final t = i / samplesPerQuarter * (math.pi / 2);
      final r = r0 * math.pow(phi, -2 * t / math.pi);
      pts.add(_toBox(pole + Offset(math.cos(theta0 + t) * r, math.sin(theta0 + t) * r)));
    }
    return pts;
  }

  static List<LineShape> _buildSquares(int count) {
    final lines = <LineShape>[];
    _subdivide(count, (square, step) {
      final (a, b) = switch (step % 4) {
        0 => (square.topRight, square.bottomRight),
        1 => (square.bottomLeft, square.bottomRight),
        2 => (square.topLeft, square.bottomLeft),
        _ => (square.topLeft, square.topRight),
      };
      lines.add(LineShape(_toBox(a), _toBox(b), role: ShapeRole.grid));
    });
    return lines;
  }

  static void _subdivide(int steps, void Function(Rect square, int step) onSquare,
      {void Function(Rect rest)? onRest}) {
    var r = const Rect.fromLTWH(0, 0, phi, 1);
    for (var step = 0; step < steps; step++) {
      switch (step % 4) {
        case 0:
          final s = r.height;
          onSquare(Rect.fromLTWH(r.left, r.top, s, s), step);
          r = Rect.fromLTWH(r.left + s, r.top, r.width - s, r.height);
        case 1:
          final s = r.width;
          onSquare(Rect.fromLTWH(r.left, r.top, s, s), step);
          r = Rect.fromLTWH(r.left, r.top + s, r.width, r.height - s);
        case 2:
          final s = r.height;
          onSquare(Rect.fromLTWH(r.right - s, r.top, s, s), step);
          r = Rect.fromLTWH(r.left, r.top, r.width - s, r.height);
        case 3:
          final s = r.width;
          onSquare(Rect.fromLTWH(r.left, r.bottom - s, s, s), step);
          r = Rect.fromLTWH(r.left, r.top, r.width, r.height - s);
      }
    }
    onRest?.call(r);
  }

  /// landscape (φ x 1) → portrait golden box normalized to 0..1 (transpose).
  /// The true spiral bulges ~0.2% outside the rectangle; clamp to the box.
  static Offset _toBox(Offset p) =>
      Offset(p.dy.clamp(0.0, 1.0), (p.dx / phi).clamp(0.0, 1.0));
}
