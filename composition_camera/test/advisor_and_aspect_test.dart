import 'package:composition_camera/features/advisor/data/rule_based_advisor.dart';
import 'package:composition_camera/features/advisor/domain/composition_advisor.dart';
import 'package:composition_camera/features/camera/domain/capture_aspect.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const advisor = RuleBasedAdvisor();

  test('defaults to rule of thirds on back camera without labels', () async {
    final s = await advisor.suggest(
      const AdvisorContext(lens: LensFacing.back, aspect: CaptureAspect.ratio3x4),
    );
    expect(s.templateId, 'thirds');
  });

  test('front camera suggests portrait', () async {
    final s = await advisor.suggest(
      const AdvisorContext(lens: LensFacing.front, aspect: CaptureAspect.ratio3x4),
    );
    expect(s.templateId, 'portrait');
  });

  test('food label suggests a food-friendly template', () async {
    final s = await advisor.suggest(const AdvisorContext(
      lens: LensFacing.back,
      aspect: CaptureAspect.ratio1x1,
      sceneLabels: [SceneLabel('Food', 0.9), SceneLabel('Drink', 0.7)],
    ));
    expect(s.templateId, 'food_roof');
    expect(s.reason, contains('Food'));
  });

  test('low-confidence labels are ignored', () async {
    final s = await advisor.suggest(const AdvisorContext(
      lens: LensFacing.back,
      aspect: CaptureAspect.ratio3x4,
      sceneLabels: [SceneLabel('building', 0.2)],
    ));
    expect(s.templateId, 'thirds');
  });

  test('road label suggests leading lines', () async {
    final s = await advisor.suggest(const AdvisorContext(
      lens: LensFacing.back,
      aspect: CaptureAspect.ratio9x16,
      sceneLabels: [SceneLabel('road', 0.8), SceneLabel('corridor', 0.6)],
    ));
    expect(s.templateId, 'leading_lines');
  });

  group('centerCropRect', () {
    test('4:3 portrait sensor image cropped to 1:1', () {
      final r = centerCropRect(3000, 4000, 1);
      expect(r, (x: 0, y: 500, width: 3000, height: 3000));
    });

    test('9:16 image cropped to 3:4 trims top/bottom', () {
      final r = centerCropRect(1080, 1920, 3 / 4);
      expect(r.width, 1080);
      expect(r.height, 1440);
      expect(r.y, 240);
    });

    test('3:4 image cropped to 9:16 trims left/right', () {
      final r = centerCropRect(3000, 4000, 9 / 16);
      expect(r.height, 4000);
      expect(r.width, 2250);
      expect(r.x, 375);
    });

    test('same ratio is untouched', () {
      expect(centerCropRect(300, 400, 3 / 4), (x: 0, y: 0, width: 300, height: 400));
    });
  });

  group('landscape support', () {
    test('frame ratio and label invert in landscape', () {
      expect(CaptureAspect.ratio3x4.frameRatio(landscape: true), closeTo(4 / 3, 1e-9));
      expect(CaptureAspect.ratio9x16.labelFor(landscape: true), '16:9');
      expect(CaptureAspect.ratio1x1.frameRatio(landscape: true), 1);
    });

    test('landscape photo is cropped to 4:3 / 16:9', () {
      final a = CaptureAspect.ratio3x4;
      expect(a.ratioForImage(4000, 3000), closeTo(4 / 3, 1e-9));
      expect(centerCropRect(4000, 3000, a.ratioForImage(4000, 3000)),
          (x: 0, y: 0, width: 4000, height: 3000));
      final r = centerCropRect(4000, 3000, CaptureAspect.ratio9x16.ratioForImage(4000, 3000));
      expect((r.width, r.height, r.y), (4000, 2250, 375));
    });

    test('tap mapping: centre stays centre, edges are scaled in', () {
      final c = frameToPreviewPoint(x: 0.5, y: 0.5, frameRatio: 4 / 3, previewRatio: 16 / 9);
      expect((c.x, c.y), (0.5, 0.5));
      // 4:3 frame cut out of a 16:9 preview -> x range shrinks to 0.125..0.875
      final l = frameToPreviewPoint(x: 0, y: 0, frameRatio: 4 / 3, previewRatio: 16 / 9);
      expect(l.x, closeTo(0.125, 1e-9));
      expect(l.y, 0);
      // 1:1 frame cut out of a portrait 3:4 preview -> y range shrinks
      final t = frameToPreviewPoint(x: 1, y: 0, frameRatio: 1, previewRatio: 3 / 4);
      expect(t.x, 1);
      expect(t.y, closeTo(0.125, 1e-9));
    });
  });

  test('CaptureAspect.next cycles', () {
    expect(CaptureAspect.ratio3x4.next, CaptureAspect.ratio9x16);
    expect(CaptureAspect.ratio1x1.next, CaptureAspect.ratio3x4);
  });
}
