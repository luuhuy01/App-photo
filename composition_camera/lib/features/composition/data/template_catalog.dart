import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import '../domain/composition_template.dart';
import '../domain/overlay_shape.dart';

/// Built-in composition templates, generated **for the real frame aspect**
/// (owner decision Q5): anything that relies on angles, circles or
/// perpendiculars is computed in an isotropic pixel space (frame = a x 1,
/// a = width/height) and only then normalized to 0..1. Nothing is stretched.
///
/// T01..T09 follow docs/01_BA_requirements.md §4; the advanced set
/// (golden triangle, dynamic symmetry, harmonic armature, phi + spiral,
/// rule of odds, S-curve, radial, depth layers, negative space) follows
/// docs/03_owner_decisions.md. `food_roof` and `travel` reproduce the
/// reference screenshot (anh_example.jpg).
class TemplateCatalog {
  TemplateCatalog._();

  static const double _t1 = 1 / 3;
  static const double _t2 = 2 / 3;
  static const double _p1 = 0.381966; // 1 - 1/phi
  static const double _p2 = 0.618034; // 1/phi

  static final Map<int, List<CompositionTemplate>> _cache = {};

  /// Templates for a portrait 3:4 frame (used by tests and the advisor).
  static List<CompositionTemplate> get all => forFrame(3 / 4);

  static CompositionTemplate get fallback => forFrame(3 / 4).first;

  static CompositionTemplate? byId(String? id, [double ratio = 3 / 4]) {
    for (final t in forFrame(ratio)) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Template list for a frame with [ratio] = width / height. Same ids and
  /// order for every ratio; cached per ratio.
  static List<CompositionTemplate> forFrame(double ratio) {
    assert(ratio > 0);
    final key = (ratio * 10000).round();
    return _cache.putIfAbsent(key, () => List.unmodifiable(_build(ratio)));
  }

  // ------------------------------------------------------------------ build

  static List<CompositionTemplate> _build(double a) {
    final g = _Geo(a);
    final landscape = a > 1;
    return [
      _thirds(g),
      _foodRoof(g),
      _center(g),
      _portrait(g),
      _travel(g),
      CompositionTemplate(
        id: 'golden_spiral',
        name: 'Xoắn ốc',
        description:
            'Xoắn ốc vàng (logarit, bán kính tăng φ mỗi 90°). Điểm cuộn là điểm nhấn. Bấm lật để đổi hướng.',
        category: TemplateCategory.classic,
        tags: const {'art', 'landscape', 'nature', 'flower', 'animal'},
        shapes: [SpiralShape()],
      ),
      CompositionTemplate(
        id: 'phi_spiral',
        name: 'Phi + xoắn',
        description: 'Lưới phi kết hợp xoắn ốc vàng: điểm cuộn rơi gần giao điểm của lưới phi.',
        category: TemplateCategory.classic,
        tags: const {'art', 'nature'},
        shapes: [..._phiLines, SpiralShape()],
      ),
      _goldenTriangle(g),
      _dynamicSymmetry(g),
      _harmonicArmature(),
      const CompositionTemplate(
        id: 'phi_grid',
        name: 'Phi',
        description: 'Lưới tỉ lệ vàng (0.382 / 0.618), chặt hơn lưới 1/3.',
        category: TemplateCategory.classic,
        tags: {'general', 'art'},
        flippable: false,
        shapes: _phiLines,
      ),
      const CompositionTemplate(
        id: 'triangle',
        name: 'Tam giác',
        description: 'Xếp ba điểm nhấn theo hình tam giác để tạo cảm giác vững chãi.',
        category: TemplateCategory.classic,
        tags: {'group', 'mountain'},
        flippable: false,
        shapes: [
          PolylineShape([Offset(0.5, 0.2), Offset(0.15, 0.8), Offset(0.85, 0.8)], closed: true),
        ],
      ),
      const CompositionTemplate(
        id: 'diagonal',
        name: 'Đường chéo',
        description: 'Căn cạnh hoặc hướng chuyển động theo đường chéo. Bấm lật để dùng đường chéo còn lại.',
        category: TemplateCategory.classic,
        tags: {'street', 'sport', 'dynamic'},
        shapes: [..._thirdsLines, LineShape(Offset(0, 1), Offset(1, 0), role: ShapeRole.guide)],
      ),
      CompositionTemplate(
        id: 'leading_lines',
        name: 'Đường dẫn',
        description: 'Hai đường hội tụ về một điểm, hợp với đường phố, hành lang, cầu.',
        category: TemplateCategory.landscape,
        tags: const {'road', 'street', 'bridge', 'corridor', 'railway'},
        flippable: false,
        shapes: [
          const LineShape(Offset(0.08, 1), Offset(0.5, 0.35), role: ShapeRole.guide),
          const LineShape(Offset(0.92, 1), Offset(0.5, 0.35), role: ShapeRole.guide),
          g.circle(0.5, 0.35, 0.04),
        ],
      ),
      _sCurve(g),
      _radial(g),
      _depthLayers(g),
      _ruleOfOdds(g, landscape),
      _negativeSpace(g, landscape),
      const CompositionTemplate(
        id: 'frame_in_frame',
        name: 'Khung trong khung',
        description: 'Dùng cửa, vòm, cành cây… làm khung bao quanh chủ thể.',
        category: TemplateCategory.architecture,
        tags: {'window', 'door', 'arch', 'travel'},
        flippable: false,
        shapes: [RectShape(Rect.fromLTRB(0.15, 0.15, 0.85, 0.85), role: ShapeRole.guide)],
      ),
      const CompositionTemplate(
        id: 'symmetry',
        name: 'Đối xứng',
        description: 'Trục đối xứng dọc và đường chân trời, hợp với kiến trúc và mặt nước phản chiếu.',
        category: TemplateCategory.architecture,
        tags: {'building', 'architecture', 'reflection', 'symmetry', 'water'},
        flippable: false,
        shapes: [
          LineShape(Offset(0.5, 0), Offset(0.5, 1), role: ShapeRole.guide),
          LineShape(Offset(0, 0.5), Offset(1, 0.5)),
          PolylineShape([Offset(0.2, 0.5), Offset(0.5, 0.2), Offset(0.8, 0.5)]),
        ],
      ),
      const CompositionTemplate(
        id: 'horizon_low',
        name: 'Bầu trời',
        description: 'Chân trời ở 1/3 dưới để nhấn mạnh bầu trời, hoàng hôn, mây.',
        category: TemplateCategory.landscape,
        tags: {'sky', 'sunset', 'cloud', 'sea'},
        flippable: false,
        shapes: [
          LineShape(Offset(_t1, 0), Offset(_t1, 1)),
          LineShape(Offset(_t2, 0), Offset(_t2, 1)),
          LineShape(Offset(0, _t2), Offset(1, _t2), role: ShapeRole.guide),
        ],
      ),
    ];
  }

  static const List<OverlayShape> _thirdsLines = [
    LineShape(Offset(_t1, 0), Offset(_t1, 1)),
    LineShape(Offset(_t2, 0), Offset(_t2, 1)),
    LineShape(Offset(0, _t1), Offset(1, _t1)),
    LineShape(Offset(0, _t2), Offset(1, _t2)),
  ];

  static const List<OverlayShape> _phiLines = [
    LineShape(Offset(_p1, 0), Offset(_p1, 1)),
    LineShape(Offset(_p2, 0), Offset(_p2, 1)),
    LineShape(Offset(0, _p1), Offset(1, _p1)),
    LineShape(Offset(0, _p2), Offset(1, _p2)),
  ];

  /// T01
  static CompositionTemplate _thirds(_Geo g) => CompositionTemplate(
        id: 'thirds',
        name: '1/3',
        description: 'Đặt điểm nhấn gần 1 trong 4 giao điểm của lưới 1/3.',
        category: TemplateCategory.basic,
        tags: const {'default', 'general', 'landscape', 'person', 'animal'},
        shapes: [..._thirdsLines, g.circle(_t2, _t1, 0.05)],
      );

  /// Reference screenshot: thirds grid + dashed "roof" + subject box.
  static CompositionTemplate _foodRoof(_Geo g) => CompositionTemplate(
        id: 'food_roof',
        name: 'Món ăn',
        description: 'Đặt món ăn vào khung nét đứt, để nền phía sau tạo thành mái tam giác (giống ảnh mẫu).',
        category: TemplateCategory.food,
        tags: const {'food', 'drink', 'dish', 'product'},
        shapes: [
          ..._thirdsLines,
          const PolylineShape([Offset(0, 0.42), Offset(0.5, 0.18), Offset(1, 0.45)]),
          g.box(0.5, 0.465, 0.28, 0.44),
        ],
      );

  /// T04
  static CompositionTemplate _center(_Geo g) => CompositionTemplate(
        id: 'center',
        name: 'Center',
        description: 'Chủ thể ở chính giữa, hợp với ảnh đối xứng, chân dung cận và đồ vật.',
        category: TemplateCategory.basic,
        tags: const {'object', 'product', 'symmetry'},
        flippable: false,
        shapes: [
          const LineShape(Offset(0.5, 0), Offset(0.5, 1)),
          const LineShape(Offset(0, 0.5), Offset(1, 0.5)),
          g.circle(0.5, 0.5, 0.045),
        ],
      );

  /// T09. On a 3:4 frame the box is exactly BA's x=0.3..0.7, y=0.12..0.88;
  /// on other ratios the box keeps the same *pixel* proportions.
  static CompositionTemplate _portrait(_Geo g) {
    const top = 0.12, bottom = 0.88;
    final halfW = 0.2 * (3 / 4) / g.a;
    return CompositionTemplate(
      id: 'portrait',
      name: 'Chân dung',
      description: 'Mắt nằm trên đường y=0.3, đỉnh đầu không vượt quá vạch y=0.15.',
      category: TemplateCategory.portrait,
      tags: const {'person', 'face', 'selfie', 'portrait'},
      flippable: false,
      shapes: [
        RectShape(Rect.fromLTRB(0.5 - halfW, top, 0.5 + halfW, bottom)),
        const LineShape(Offset(0, 0.3), Offset(1, 0.3), role: ShapeRole.guide),
        LineShape(Offset(0.5 - halfW, 0.15), Offset(0.5 + halfW, 0.15)),
      ],
    );
  }

  static CompositionTemplate _travel(_Geo g) => CompositionTemplate(
        id: 'travel',
        name: 'Travel',
        description: 'Người nhỏ ở 1/3 phải, đường chân trời ở 1/3 dưới để khoe phong cảnh.',
        category: TemplateCategory.landscape,
        tags: const {'travel', 'landscape', 'beach', 'mountain', 'sky', 'person'},
        shapes: [
          ..._thirdsLines,
          const LineShape(Offset(0, _t2), Offset(1, _t2), role: ShapeRole.guide),
          g.boxAnchoredBottom(_t2, 0.8, 0.14, 0.43),
        ],
      );

  /// Golden triangle: main diagonal + perpendiculars from the two other corners.
  static CompositionTemplate _goldenTriangle(_Geo g) {
    const bl = Offset(0, 1), tl = Offset.zero;
    final tr = Offset(g.a, 0), br = Offset(g.a, 1);
    final f1 = _Geo.foot(tl, bl, tr);
    final f2 = _Geo.foot(br, bl, tr);
    return CompositionTemplate(
      id: 'golden_triangle',
      name: 'Tam giác vàng',
      description: 'Đường chéo chính và hai đường vuông góc từ hai góc còn lại. Đặt chủ thể tại chân đường vuông góc.',
      category: TemplateCategory.classic,
      tags: const {'art', 'street', 'dynamic', 'architecture'},
      shapes: [
        g.line(bl, tr, ShapeRole.guide),
        g.line(tl, f1, ShapeRole.guide),
        g.line(br, f2, ShapeRole.guide),
        g.circlePx(f1, 0.035 * g.m),
        g.circlePx(f2, 0.035 * g.m),
      ],
    );
  }

  /// Dynamic symmetry (Hambidge): both diagonals + the four reciprocals
  /// (from each corner, perpendicular to the diagonal it is not on, up to the edge).
  static CompositionTemplate _dynamicSymmetry(_Geo g) {
    const tl = Offset.zero, bl = Offset(0, 1);
    final tr = Offset(g.a, 0), br = Offset(g.a, 1);
    OverlayShape reciprocal(Offset corner, Offset d1, Offset d2) {
      final dir = d2 - d1;
      final perp = Offset(-dir.dy, dir.dx);
      final inward = g.inside(corner + perp * 1e-3) ? perp : -perp;
      return g.line(corner, g.clipRay(corner, inward), ShapeRole.grid);
    }

    return CompositionTemplate(
      id: 'dynamic_symmetry',
      name: 'Dynamic symmetry',
      description: 'Hai đường chéo và bốn đường đối ứng vuông góc. Đặt điểm nhấn trên các giao điểm.',
      category: TemplateCategory.classic,
      tags: const {'art', 'architecture', 'street'},
      flippable: false,
      shapes: [
        g.line(tl, br, ShapeRole.guide),
        g.line(bl, tr, ShapeRole.guide),
        reciprocal(tl, bl, tr),
        reciprocal(br, bl, tr),
        reciprocal(tr, tl, br),
        reciprocal(bl, tl, br),
      ],
    );
  }

  /// Harmonic armature: diagonals + lines from each corner to the midpoints of
  /// the two opposite sides. Affine-invariant, so normalized coordinates are exact.
  static CompositionTemplate _harmonicArmature() {
    const tl = Offset(0, 0), tr = Offset(1, 0), bl = Offset(0, 1), br = Offset(1, 1);
    const mt = Offset(0.5, 0), mb = Offset(0.5, 1), ml = Offset(0, 0.5), mr = Offset(1, 0.5);
    return const CompositionTemplate(
      id: 'harmonic_armature',
      name: 'Harmonic',
      description: 'Khung hài hoà: hai đường chéo + nối mỗi góc với trung điểm hai cạnh đối diện. Giao điểm là vị trí mạnh.',
      category: TemplateCategory.classic,
      tags: {'art', 'painting', 'architecture'},
      flippable: false,
      shapes: [
        LineShape(tl, br, role: ShapeRole.guide),
        LineShape(bl, tr, role: ShapeRole.guide),
        LineShape(tl, mb),
        LineShape(tl, mr),
        LineShape(tr, mb),
        LineShape(tr, ml),
        LineShape(bl, mt),
        LineShape(bl, mr),
        LineShape(br, mt),
        LineShape(br, ml),
        PolylineShape([mt, mr, mb, ml], closed: true, role: ShapeRole.grid),
      ],
    );
  }

  static CompositionTemplate _sCurve(_Geo g) {
    const p0 = Offset(0.25, 1), p1 = Offset(1.05, 0.78), p2 = Offset(-0.05, 0.42), p3 = Offset(0.7, 0.12);
    return CompositionTemplate(
      id: 's_curve',
      name: 'Đường cong S',
      description: 'Dẫn mắt theo đường cong chữ S (con đường, dòng sông, bờ biển).',
      category: TemplateCategory.landscape,
      tags: const {'river', 'road', 'coast', 'nature'},
      shapes: [
        PolylineShape([
          for (var i = 0; i <= 40; i++) _clamp01(_bezier(p0, p1, p2, p3, i / 40)),
        ]),
        g.circle(0.7, 0.12, 0.035),
      ],
    );
  }

  /// Radial / converging: rays at equal *angles* from the center.
  static CompositionTemplate _radial(_Geo g) {
    final c = Offset(g.a / 2, 0.5);
    final r = 0.09 * g.m;
    return CompositionTemplate(
      id: 'radial',
      name: 'Hội tụ',
      description: 'Các đường toả ra từ tâm (hoặc hội tụ về tâm). Đặt chủ thể tại điểm hội tụ.',
      category: TemplateCategory.architecture,
      tags: const {'tunnel', 'flower', 'stairs', 'corridor'},
      flippable: false,
      shapes: [
        for (var i = 0; i < 12; i++)
          g.line(
            c + Offset.fromDirection(i * math.pi / 6, r),
            g.clipRay(c, Offset.fromDirection(i * math.pi / 6)),
            ShapeRole.grid,
          ),
        g.circlePx(c, r),
      ],
    );
  }

  /// Foreground / midground / background bands.
  static CompositionTemplate _depthLayers(_Geo g) => CompositionTemplate(
        id: 'depth_layers',
        name: 'Tiền-trung-hậu',
        description: 'Ba lớp chiều sâu: vật tiền cảnh ở dưới, chủ thể ở giữa, hậu cảnh phía trên.',
        category: TemplateCategory.landscape,
        tags: const {'landscape', 'travel', 'mountain', 'nature'},
        shapes: [
          const LineShape(Offset(0, 0.4), Offset(1, 0.4), role: ShapeRole.guide),
          const LineShape(Offset(0, 0.72), Offset(1, 0.72), role: ShapeRole.guide),
          g.box(0.2, 0.86, 0.3, 0.2),
          g.circle(_t2, 0.56, 0.06),
        ],
      );

  /// Rule of odds: three subjects, the main one in the middle and higher.
  static CompositionTemplate _ruleOfOdds(_Geo g, bool landscape) => CompositionTemplate(
        id: 'rule_of_odds',
        name: 'Bộ ba',
        description: 'Quy tắc số lẻ: nhóm 3 chủ thể, chủ thể chính ở giữa và cao hơn.',
        category: TemplateCategory.portrait,
        tags: const {'group', 'family', 'object'},
        flippable: false,
        shapes: [
          g.circle(0.5, landscape ? 0.42 : 0.45, 0.08),
          g.circle(0.3, 0.6, 0.065),
          g.circle(0.7, 0.6, 0.065),
          const LineShape(Offset(0, 0.6), Offset(1, 0.6)),
        ],
      );

  /// Negative space: small subject near a thirds point, the rest left empty.
  static CompositionTemplate _negativeSpace(_Geo g, bool landscape) => CompositionTemplate(
        id: 'negative_space',
        name: 'Khoảng trống',
        description: 'Chủ thể nhỏ ở một góc, phần còn lại để trống để tạo cảm giác tối giản.',
        category: TemplateCategory.basic,
        tags: const {'minimal', 'sky', 'sea', 'bird'},
        shapes: [
          g.circle(0.25, 0.75, 0.05),
          RectShape(
            landscape ? const Rect.fromLTRB(0.4, 0.08, 0.94, 0.9) : const Rect.fromLTRB(0.38, 0.06, 0.94, 0.62),
            role: ShapeRole.guide,
          ),
        ],
      );

  static Offset _bezier(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
    final u = 1 - t;
    return p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t);
  }

  static Offset _clamp01(Offset p) => Offset(p.dx.clamp(0.0, 1.0), p.dy.clamp(0.0, 1.0));
}

/// Isotropic geometry helpers. Pixel space: x ∈ [0, a], y ∈ [0, 1].
class _Geo {
  _Geo(this.a) : m = math.min(a, 1);

  final double a;

  /// Shorter frame side in pixel units (sizes are relative to it).
  final double m;

  Offset norm(Offset px) => Offset((px.dx / a).clamp(0.0, 1.0), px.dy.clamp(0.0, 1.0));

  bool inside(Offset px) => px.dx >= 0 && px.dx <= a && px.dy >= 0 && px.dy <= 1;

  LineShape line(Offset p, Offset q, ShapeRole role) => LineShape(norm(p), norm(q), role: role);

  /// Circle at a normalized center, radius = r × shorter side.
  EllipseShape circle(double nx, double ny, double r) => circlePx(Offset(nx * a, ny), r * m);

  /// Circle at a pixel center with a pixel radius.
  EllipseShape circlePx(Offset c, double r) =>
      EllipseShape(Rect.fromLTRB((c.dx - r) / a, c.dy - r, (c.dx + r) / a, c.dy + r));

  /// Box centered at a normalized point; w/h relative to the shorter side.
  RectShape box(double nx, double ny, double w, double h) {
    final cx = nx * a;
    return RectShape(Rect.fromLTRB((cx - w * m / 2) / a, ny - h * m / 2, (cx + w * m / 2) / a, ny + h * m / 2));
  }

  /// Person-like box centered on x = 2/3, standing on [bottom]; w/h relative to the shorter side.
  RectShape boxAnchoredBottom(double horizon, double bottom, double w, double h) {
    final cx = (2 / 3) * a;
    final top = math.max(bottom - h * m, horizon - 0.25);
    return RectShape(Rect.fromLTRB((cx - w * m / 2) / a, top, (cx + w * m / 2) / a, bottom));
  }

  /// First intersection of a ray from [p] (inside the frame) with the border.
  Offset clipRay(Offset p, Offset dir) {
    var t = double.infinity;
    if (dir.dx > 1e-12) t = math.min(t, (a - p.dx) / dir.dx);
    if (dir.dx < -1e-12) t = math.min(t, -p.dx / dir.dx);
    if (dir.dy > 1e-12) t = math.min(t, (1 - p.dy) / dir.dy);
    if (dir.dy < -1e-12) t = math.min(t, -p.dy / dir.dy);
    return p + dir * t;
  }

  /// Foot of the perpendicular from [p] onto line [a1]-[a2].
  static Offset foot(Offset p, Offset a1, Offset a2) {
    final d = a2 - a1;
    final t = ((p.dx - a1.dx) * d.dx + (p.dy - a1.dy) * d.dy) / (d.dx * d.dx + d.dy * d.dy);
    return a1 + d * t;
  }
}
