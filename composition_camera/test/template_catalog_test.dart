import 'dart:math' as math;
import 'dart:ui';

import 'package:composition_camera/features/composition/data/template_catalog.dart';
import 'package:composition_camera/features/composition/domain/composition_template.dart';
import 'package:composition_camera/features/composition/domain/overlay_shape.dart';
import 'package:flutter_test/flutter_test.dart';

Matcher near(Offset o) => predicate<Offset>((p) => (p - o).distance < 1e-6, 'near $o');

void main() {
  group('TemplateCatalog', () {
    test('has at least 12 templates with unique ids', () {
      final ids = TemplateCatalog.all.map((t) => t.id).toList();
      expect(ids.length, greaterThanOrEqualTo(12));
      expect(ids.toSet().length, ids.length);
    });

    test('every point of every template is inside the normalized frame', () {
      for (final t in TemplateCatalog.all) {
        for (final s in t.shapes) {
          for (final p in s.points) {
            expect(p.dx, inInclusiveRange(0, 1), reason: '${t.id} $p');
            expect(p.dy, inInclusiveRange(0, 1), reason: '${t.id} $p');
          }
        }
      }
    });

    test('every template has a name, description and at least one shape', () {
      for (final t in TemplateCatalog.all) {
        expect(t.name, isNotEmpty);
        expect(t.description, isNotEmpty);
        expect(t.shapes, isNotEmpty, reason: t.id);
      }
    });

    test('byId / fallback', () {
      expect(TemplateCatalog.byId('thirds')!.id, 'thirds');
      expect(TemplateCatalog.byId('nope'), isNull);
      expect(TemplateCatalog.byId(null), isNull);
      expect(TemplateCatalog.fallback.id, 'thirds');
    });
  });

  // Geometry fixtures from docs/01_BA_requirements.md §4 (review M10).
  group('BA geometry T01..T09', () {
    test('T01 thirds lines at 1/3 and 2/3', () {
      final lines = TemplateCatalog.byId('thirds')!.shapes.whereType<LineShape>().toList();
      final xs = lines.where((l) => l.from.dx == l.to.dx).map((l) => l.from.dx).toList()..sort();
      final ys = lines.where((l) => l.from.dy == l.to.dy).map((l) => l.from.dy).toList()..sort();
      expect(xs, [closeTo(1 / 3, 1e-9), closeTo(2 / 3, 1e-9)]);
      expect(ys, [closeTo(1 / 3, 1e-9), closeTo(2 / 3, 1e-9)]);
    });

    test('T02 phi grid at 0.382 / 0.618', () {
      final xs = TemplateCatalog.byId('phi_grid')!.shapes
          .whereType<LineShape>()
          .where((l) => l.from.dx == l.to.dx)
          .map((l) => l.from.dx)
          .toList()
        ..sort();
      expect(xs, [closeTo(0.382, 1e-3), closeTo(0.618, 1e-3)]);
    });

    test('T04 center axes through (0.5, 0.5)', () {
      final lines = TemplateCatalog.byId('center')!.shapes.whereType<LineShape>().toList();
      expect(lines.any((l) => l.from.dx == 0.5 && l.to.dx == 0.5), isTrue);
      expect(lines.any((l) => l.from.dy == 0.5 && l.to.dy == 0.5), isTrue);
    });

    test('T05 diagonal from (0,1) to (1,0)', () {
      final guides = TemplateCatalog.byId('diagonal')!.shapes.whereType<LineShape>().where((l) => l.role == ShapeRole.guide);
      expect(guides.any((l) => l.from == const Offset(0, 1) && l.to == const Offset(1, 0)), isTrue);
    });

    test('T06 closed triangle (0.5,0.2),(0.15,0.8),(0.85,0.8)', () {
      final tri = TemplateCatalog.byId('triangle')!.shapes.single as PolylineShape;
      expect(tri.closed, isTrue);
      expect(tri.vertices, [const Offset(0.5, 0.2), const Offset(0.15, 0.8), const Offset(0.85, 0.8)]);
    });

    test('T07 leading lines converge at (0.5,0.35)', () {
      final ls = TemplateCatalog.byId('leading_lines')!.shapes.whereType<LineShape>().toList();
      expect(ls.map((l) => l.from).toSet(), {const Offset(0.08, 1), const Offset(0.92, 1)});
      expect(ls.every((l) => l.to == const Offset(0.5, 0.35)), isTrue);
    });

    test('T08 frame 0.15..0.85', () {
      final r = (TemplateCatalog.byId('frame_in_frame')!.shapes.single as RectShape).rect;
      expect(r, const Rect.fromLTRB(0.15, 0.15, 0.85, 0.85));
    });

    test('T09 portrait box, eye line 0.3, head limit 0.15', () {
      final shapes = TemplateCatalog.byId('portrait')!.shapes;
      final r = shapes.whereType<RectShape>().single.rect;
      for (final (got, want) in [(r.left, 0.3), (r.top, 0.12), (r.right, 0.7), (r.bottom, 0.88)]) {
        expect(got, closeTo(want, 1e-9));
      }
      final ys = shapes.whereType<LineShape>().map((l) => l.from.dy).toSet();
      expect(ys, {0.3, 0.15});
    });
  });

  group('Mirroring', () {
    test('horizontal mirror flips x and keeps y', () {
      const line = LineShape(Offset(0.2, 0.3), Offset(0.4, 0.9));
      final m = line.mirrored(horizontal: true);
      expect(m.from, near(const Offset(0.8, 0.3)));
      expect(m.to, near(const Offset(0.6, 0.9)));
      expect(m.role, line.role);
    });

    test('mirrored rect stays normalized (left <= right)', () {
      const r = RectShape(Rect.fromLTRB(0.1, 0.2, 0.3, 0.4));
      final m = r.mirrored(horizontal: true, vertical: true);
      expect(m.rect.left, closeTo(0.7, 1e-9));
      expect(m.rect.right, closeTo(0.9, 1e-9));
      expect(m.rect.top, closeTo(0.6, 1e-9));
      expect(m.rect.bottom, closeTo(0.8, 1e-9));
    });

    test('template mirrored without flags returns same instance', () {
      final t = TemplateCatalog.byId('food_roof')!;
      expect(identical(t.mirrored(), t), isTrue);
      expect(identical(t.mirrored(horizontal: true), t), isFalse);
    });
  });

  group('T03 SpiralShape (logarithmic)', () {
    final spiral = SpiralShape();

    test('radius from the eye shrinks by φ every quarter turn', () {
      // Measure in an isotropic space: golden box is 1 wide and φ tall.
      Offset iso(Offset p) => Offset(p.dx, p.dy * SpiralShape.phi);
      final eye = iso(spiral.eye);
      const perQuarter = 32;
      for (var q = 0; q < 6; q++) {
        final r1 = (iso(spiral.vertices[q * perQuarter]) - eye).distance;
        final r2 = (iso(spiral.vertices[(q + 1) * perQuarter]) - eye).distance;
        expect(r1 / r2, closeTo(SpiralShape.phi, 0.02), reason: 'quarter $q');
      }
    });

    test('passes through the Fibonacci square corners', () {
      // quarter-turn samples land on the corners of successive squares
      expect(spiral.vertices.first, near(const Offset(1, 0)));
      expect((spiral.vertices[32] - const Offset(0, 1 / SpiralShape.phi)).distance, lessThan(1e-3));
    });

    test('eye is the golden-section point of the box', () {
      expect(spiral.eye.dx, closeTo(0.7236, 0.01));
      expect(spiral.eye.dy, closeTo(0.7236, 0.01));
    });

    test('first square divider is the 0.618 line', () {
      final first = spiral.squareLines.first;
      expect(first.from.dy, closeTo(0.618034, 1e-4));
      expect(first.to.dy, closeTo(0.618034, 1e-4));
    });

    test('fitBox keeps the golden aspect on 3:4, 9:16 and 1:1 frames', () {
      for (final (w, h) in [(300.0, 400.0), (225.0, 400.0), (400.0, 400.0)]) {
        final box = SpiralShape.fitBox(w, h).box;
        expect(box.width / box.height, closeTo(w > h ? SpiralShape.phi : 1 / SpiralShape.phi, 1e-9));
        expect(box.left >= -1e-9 && box.top >= -1e-9, isTrue);
        expect(box.right <= w + 1e-9 && box.bottom <= h + 1e-9, isTrue);
        expect(math.max((w - box.width).abs(), (h - box.height).abs()) > 0 || w == h, isTrue);
      }
    });
  });

  // Owner decision Q5: advanced templates, computed for the real frame ratio.
  group('forFrame (3:4, 9:16, 1:1, 4:3, 16:9)', () {
    const ratios = [3 / 4, 9 / 16, 1.0, 4 / 3, 16 / 9];
    const advanced = [
      'golden_triangle',
      'dynamic_symmetry',
      'harmonic_armature',
      'phi_spiral',
      'rule_of_odds',
      's_curve',
      'radial',
      'depth_layers',
      'negative_space',
    ];

    test('same ids, in the same order, for every ratio; includes the advanced set', () {
      final ids = TemplateCatalog.forFrame(3 / 4).map((t) => t.id).toList();
      expect(ids, containsAll(advanced));
      expect(ids.length, greaterThanOrEqualTo(22));
      for (final r in ratios) {
        expect(TemplateCatalog.forFrame(r).map((t) => t.id).toList(), ids, reason: 'ratio $r');
      }
    });

    test('results are cached per ratio', () {
      expect(identical(TemplateCatalog.forFrame(4 / 3), TemplateCatalog.forFrame(4 / 3)), isTrue);
    });

    test('all points stay inside the frame for every ratio', () {
      for (final r in ratios) {
        for (final t in TemplateCatalog.forFrame(r)) {
          for (final s in t.shapes) {
            for (final p in s.points) {
              expect(p.dx >= -1e-9 && p.dx <= 1 + 1e-9 && p.dy >= -1e-9 && p.dy <= 1 + 1e-9, isTrue,
                  reason: '${t.id} @ $r: $p');
            }
          }
        }
      }
    });

    Offset px(Offset n, double a) => Offset(n.dx * a, n.dy);
    CompositionTemplate byId(String id, double r) => TemplateCatalog.byId(id, r)!;

    test('circles are round in pixels (not stretched) on every ratio', () {
      for (final r in ratios) {
        final e = byId('thirds', r).shapes.whereType<EllipseShape>().single.rect;
        expect(e.width * r, closeTo(e.height, 1e-9), reason: 'ratio $r');
      }
    });

    test('golden triangle: perpendiculars meet the diagonal at 90° in pixel space', () {
      for (final r in ratios) {
        final lines = byId('golden_triangle', r).shapes.whereType<LineShape>().toList();
        final diag = px(lines[0].to, r) - px(lines[0].from, r);
        for (final l in lines.skip(1)) {
          final perp = px(l.to, r) - px(l.from, r);
          final cos = (diag.dx * perp.dx + diag.dy * perp.dy) / (diag.distance * perp.distance);
          expect(cos.abs(), lessThan(1e-9), reason: 'ratio $r');
        }
      }
    });

    test('dynamic symmetry: reciprocals are perpendicular to a diagonal and end on the border', () {
      for (final r in ratios) {
        final lines = byId('dynamic_symmetry', r).shapes.whereType<LineShape>().toList();
        final d1 = px(lines[0].to, r) - px(lines[0].from, r);
        final d2 = px(lines[1].to, r) - px(lines[1].from, r);
        for (final l in lines.skip(2)) {
          final v = px(l.to, r) - px(l.from, r);
          double cos(Offset d) => (d.dx * v.dx + d.dy * v.dy) / (d.distance * v.distance);
          expect(math.min(cos(d1).abs(), cos(d2).abs()), lessThan(1e-9), reason: 'ratio $r');
          final e = l.to;
          final onBorder = e.dx.abs() < 1e-9 || (e.dx - 1).abs() < 1e-9 || e.dy.abs() < 1e-9 || (e.dy - 1).abs() < 1e-9;
          expect(onBorder, isTrue, reason: 'ratio $r end $e');
        }
      }
    });

    test('radial rays are 30° apart in pixel space', () {
      for (final r in ratios) {
        final rays = byId('radial', r).shapes.whereType<LineShape>().toList();
        expect(rays.length, 12);
        for (var i = 0; i < 12; i++) {
          final v = px(rays[i].to, r) - px(rays[i].from, r);
          final expected = i * math.pi / 6;
          final diff = math.atan2(math.sin(v.direction - expected), math.cos(v.direction - expected));
          expect(diff.abs(), lessThan(1e-6), reason: 'ratio $r ray $i');
        }
      }
    });

    test('portrait box keeps the same pixel proportions across ratios', () {
      double pixelAspect(double r) {
        final b = byId('portrait', r).shapes.whereType<RectShape>().single.rect;
        return b.width * r / b.height;
      }

      final ref = pixelAspect(3 / 4);
      for (final r in ratios) {
        expect(pixelAspect(r), closeTo(ref, 1e-9), reason: 'ratio $r');
      }
      expect(byId('portrait', 3 / 4).shapes.whereType<RectShape>().single.rect.left, closeTo(0.3, 1e-9));
    });

    test('spiral golden box is transposed (landscape) on landscape frames', () {
      final p = SpiralShape.fitBox(400, 300);
      expect(p.transposed, isTrue);
      expect(p.box.width / p.box.height, closeTo(SpiralShape.phi, 1e-9));
      final q = SpiralShape.fitBox(300, 400);
      expect(q.transposed, isFalse);
      expect(q.box.width / q.box.height, closeTo(1 / SpiralShape.phi, 1e-9));
    });

    test('spiral mirror flags flip in frame space after transposition', () {
      final s = SpiralShape();
      const box = Rect.fromLTWH(0, 0, 100, 100);
      final a = s.toFrame(const Offset(0.1, 0.2), box, true);
      final b = s.mirrored(horizontal: true).toFrame(const Offset(0.1, 0.2), box, true);
      expect(a.dy, closeTo(b.dy, 1e-9));
      expect(a.dx + b.dx, closeTo(100, 1e-9));
    });
  });
}
