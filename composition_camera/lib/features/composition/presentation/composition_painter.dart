import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../domain/composition_template.dart';
import '../domain/overlay_shape.dart';

/// Stroke style per [ShapeRole], scaled for full preview or small thumbnails.
@immutable
class OverlayStyle {
  const OverlayStyle({
    this.color = Colors.white,
    this.gridWidth = 1.0,
    this.guideWidth = 2.0,
    this.subjectWidth = 2.5,
    this.dash = 8,
    this.gap = 6,
    this.opacity = 0.9,
  });

  /// Compact style for template thumbnails.
  const OverlayStyle.thumbnail()
      : this(gridWidth: 0.6, guideWidth: 1.0, subjectWidth: 1.2, dash: 3, gap: 2.5);

  final Color color;
  final double gridWidth;
  final double guideWidth;
  final double subjectWidth;
  final double dash;
  final double gap;
  final double opacity;

  @override
  bool operator ==(Object other) =>
      other is OverlayStyle &&
      other.color == color &&
      other.gridWidth == gridWidth &&
      other.guideWidth == guideWidth &&
      other.subjectWidth == subjectWidth &&
      other.dash == dash &&
      other.gap == gap &&
      other.opacity == opacity;

  @override
  int get hashCode => Object.hash(color, gridWidth, guideWidth, subjectWidth, dash, gap, opacity);
}

class CompositionPainter extends CustomPainter {
  CompositionPainter({required this.template, this.style = const OverlayStyle()});

  final CompositionTemplate? template;
  final OverlayStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final t = template;
    if (t == null || size.isEmpty) return;
    for (final shape in t.shapes) {
      if (shape is SpiralShape) {
        // Golden box fitted with a uniform scale (transposed on landscape
        // frames) → never stretched (review M10, owner Q5).
        final (:box, :transposed) = SpiralShape.fitBox(size.width, size.height);
        Offset bx(Offset n) => shape.toFrame(n, box, transposed);
        for (final l in shape.squareLines) {
          _stroke(canvas, Path()..moveTo(bx(l.from).dx, bx(l.from).dy)..lineTo(bx(l.to).dx, bx(l.to).dy),
              ShapeRole.grid);
        }
        _stroke(canvas, Path()..addPolygon([for (final v in shape.vertices) bx(v)], false), shape.role);
        continue;
      }
      _stroke(canvas, _framePath(shape, size), shape.role);
    }
  }

  Path _framePath(OverlayShape shape, Size size) {
    Offset px(Offset n) => Offset(n.dx * size.width, n.dy * size.height);
    Rect pr(Rect n) => Rect.fromPoints(px(n.topLeft), px(n.bottomRight));
    final path = Path();
    switch (shape) {
      case LineShape(:final from, :final to):
        path
          ..moveTo(px(from).dx, px(from).dy)
          ..lineTo(px(to).dx, px(to).dy);
      case PolylineShape(:final vertices, :final closed):
        if (vertices.isNotEmpty) path.addPolygon([for (final v in vertices) px(v)], closed);
      case RectShape(:final rect):
        path.addRect(pr(rect));
      case EllipseShape(:final rect):
        path.addOval(pr(rect));
      case SpiralShape():
        break; // handled in paint()
    }
    return path;
  }

  void _stroke(Canvas canvas, Path path, ShapeRole role) {
    final width = switch (role) {
      ShapeRole.grid => style.gridWidth,
      ShapeRole.guide => style.guideWidth,
      ShapeRole.subject => style.subjectWidth,
    };
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true
      ..strokeWidth = width
      ..color = style.color.withValues(alpha: style.opacity * (role == ShapeRole.grid ? 0.75 : 1.0));
    // Soft shadow keeps white lines readable on bright scenes.
    final shadow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width + 1.5
      ..color = Colors.black.withValues(alpha: 0.25 * style.opacity);
    final toDraw = role == ShapeRole.grid ? path : dashPath(path, style.dash, style.gap);
    canvas
      ..drawPath(toDraw, shadow)
      ..drawPath(toDraw, paint);
  }

  /// identical(): mirrored variants share the template id but differ in shapes.
  /// The screen caches the displayed template, so this stays false across
  /// unrelated rebuilds (e.g. zoom) – review m02.
  @override
  bool shouldRepaint(CompositionPainter old) => !identical(old.template, template) || old.style != style;
}

/// Converts a path into a dashed path.
Path dashPath(Path source, double dash, double gap) {
  final out = Path();
  for (final ui.PathMetric metric in source.computeMetrics()) {
    var distance = 0.0;
    while (distance < metric.length) {
      final end = (distance + dash).clamp(0.0, metric.length);
      out.addPath(metric.extractPath(distance, end), Offset.zero);
      distance += dash + gap;
    }
  }
  return out;
}
