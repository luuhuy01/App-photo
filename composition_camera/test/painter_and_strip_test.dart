import 'package:composition_camera/features/composition/data/template_catalog.dart';
import 'package:composition_camera/features/composition/presentation/composition_painter.dart';
import 'package:composition_camera/features/composition/presentation/template_strip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('every template paints without throwing on 3 aspects', (tester) async {
    for (final size in const [Size(300, 400), Size(225, 400), Size(300, 300)]) {
      for (final t in TemplateCatalog.all) {
        await tester.pumpWidget(MaterialApp(
          home: Center(
            child: SizedBox.fromSize(
              size: size,
              child: CustomPaint(painter: CompositionPainter(template: t.mirrored(horizontal: true))),
            ),
          ),
        ));
        expect(tester.takeException(), isNull, reason: '${t.id} $size');
      }
    }
  });

  test('dashPath produces a shorter total length than the source', () {
    final src = Path()
      ..moveTo(0, 0)
      ..lineTo(100, 0);
    final len = dashPath(src, 8, 6).computeMetrics().fold<double>(0, (a, m) => a + m.length);
    expect(len, inInclusiveRange(55, 65));
  });

  test('shouldRepaint only when template instance or style changes', () {
    final t = TemplateCatalog.byId('thirds')!;
    final a = CompositionPainter(template: t);
    expect(CompositionPainter(template: t).shouldRepaint(a), isFalse);
    expect(CompositionPainter(template: t, style: const OverlayStyle(opacity: 0.5)).shouldRepaint(a), isTrue);
    expect(CompositionPainter(template: t.mirrored(horizontal: true)).shouldRepaint(a), isTrue);
  });

  testWidgets('TemplateStrip: favorites first, select, and toggle keeps selection', (tester) async {
    String selected = 'thirds';
    var visible = true;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => TemplateStrip(
            templates: TemplateCatalog.all,
            selectedId: selected,
            overlayVisible: visible,
            favoriteIds: const {'portrait'},
            onSelected: (t) => setState(() {
              selected = t.id;
              visible = true;
            }),
            onToggleOverlay: () => setState(() => visible = !visible),
          ),
        ),
      ),
    ));

    final toggle = tester.getTopLeft(find.byKey(const ValueKey('tile_toggle')));
    final portrait = tester.getTopLeft(find.byKey(const ValueKey('tile_portrait')));
    final thirds = tester.getTopLeft(find.byKey(const ValueKey('tile_thirds')));
    expect(toggle.dx < portrait.dx && portrait.dx < thirds.dx, isTrue);

    await tester.tap(find.byKey(const ValueKey('tile_food_roof')));
    await tester.pump();
    expect(selected, 'food_roof');

    // M09: turning the overlay off keeps the selected template.
    await tester.tap(find.byKey(const ValueKey('tile_toggle')));
    await tester.pump();
    expect(visible, isFalse);
    expect(selected, 'food_roof');
    expect(find.text('Bật khung'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tile_toggle')));
    await tester.pump();
    expect(visible, isTrue);
    expect(selected, 'food_roof');
  });
}
