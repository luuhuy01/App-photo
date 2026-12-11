// Renders contact sheets of all templates (portrait 3:4 and landscape 4:3).
// Regenerate with: flutter test --update-goldens test/golden_templates_test.dart
// Tagged 'golden': pixel output differs per OS (fonts/anti-aliasing), so CI on
// macOS/Linux runs `flutter test --exclude-tags golden`; goldens are made on Windows.
@Tags(['golden'])
library;

import 'package:composition_camera/features/composition/data/template_catalog.dart';
import 'package:composition_camera/features/composition/presentation/composition_painter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _sheet(WidgetTester tester, double ratio, String golden) async {
  final templates = TemplateCatalog.forFrame(ratio);
  const sheetW = 1200.0, gap = 12.0;
  final perRow = ratio < 1 ? 4 : 3;
  final cellW = (sheetW - gap * (perRow - 1)) / perRow;
  final cellH = cellW / ratio;
  final rows = (templates.length / perRow).ceil();
  tester.view.physicalSize = Size(sheetW, rows * (cellH + gap));
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    home: RepaintBoundary(
      key: const ValueKey('sheet'),
      child: ColoredBox(
        color: const Color(0xFF1C1C1E),
        child: Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final t in templates)
              Container(
                width: cellW,
                height: cellH,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF5A7FA8), Color(0xFF8A6D4B)],
                  ),
                ),
                child: Stack(fit: StackFit.expand, children: [
                  CustomPaint(painter: CompositionPainter(template: t)),
                  Positioned(
                    left: 6,
                    top: 4,
                    child: Text(t.id, style: const TextStyle(color: Colors.yellow, fontSize: 14)),
                  ),
                ]),
              ),
          ],
        ),
      ),
    ),
  ));
  await expectLater(find.byKey(const ValueKey('sheet')), matchesGoldenFile(golden));
}

void main() {
  testWidgets('template contact sheet – portrait 3:4', (tester) async {
    await _sheet(tester, 3 / 4, 'goldens/templates.png');
  });

  testWidgets('template contact sheet – landscape 4:3', (tester) async {
    await _sheet(tester, 4 / 3, 'goldens/templates_landscape.png');
  });
}
