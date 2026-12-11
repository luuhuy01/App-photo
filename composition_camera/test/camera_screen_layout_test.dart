import 'package:composition_camera/core/app_theme.dart';
import 'package:composition_camera/features/advisor/data/rule_based_advisor.dart';
import 'dart:io';

import 'package:composition_camera/features/camera/data/camera_session.dart';
import 'package:composition_camera/features/camera/data/photo_processor.dart';
import 'package:composition_camera/features/camera/presentation/camera_screen.dart';
import 'package:composition_camera/features/composition/data/settings_repository.dart';
import 'package:composition_camera/features/composition/data/template_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Session without the camera plugin (no platform channels in tests).
class _FakeSession extends CameraSession {
  final landscapeCalls = <bool>[];

  @override
  Future<void> start() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> setLandscapeUi(bool landscape) async => landscapeCalls.add(landscape);
}

Future<(_FakeSession, InMemorySettingsRepository)> _pump(
  WidgetTester tester,
  Size size, {
  AppSettings settings = const AppSettings(),
  PhotoProcessor? processor,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final session = _FakeSession();
  final repo = InMemorySettingsRepository(settings);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.dark,
    home: CameraScreen(
      templatesFor: TemplateCatalog.forFrame,
      settingsRepository: repo,
      advisor: const RuleBasedAdvisor(),
      session: session,
      photoProcessor: processor ?? PhotoProcessor(pendingDirectory: () async => Directory.systemTemp.createTempSync('cc_empty_')),
    ),
  ));
  await tester.pump();
  // settings restore does real file I/O (pending folder): let it finish
  // (each await in the I/O chain needs a real-time slice + a pump)
  for (var i = 0; i < 15; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump();
  }
  return (session, repo);
}

void main() {
  testWidgets('portrait: column layout, 3:4 viewport, capture locked to portrait', (tester) async {
    final (s, _) = await _pump(tester, const Size(400, 860));
    expect(find.byKey(const ValueKey('layout_portrait')), findsOneWidget);
    final vp = tester.getSize(find.byKey(const ValueKey('viewport')));
    expect(vp.width / vp.height, closeTo(3 / 4, 0.01));
    expect(find.text('3:4'), findsOneWidget);
    expect(s.landscapeCalls, [false]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Q1 landscape: row layout, 4:3 viewport, capture locked to landscape', (tester) async {
    final (s, _) = await _pump(tester, const Size(860, 400));
    expect(find.byKey(const ValueKey('layout_landscape')), findsOneWidget);
    final vp = tester.getSize(find.byKey(const ValueKey('viewport')));
    expect(vp.width / vp.height, closeTo(4 / 3, 0.01));
    expect(find.text('4:3'), findsOneWidget);
    expect(s.landscapeCalls, [true]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('aspect button cycles 4:3 → 16:9 → 1:1 in landscape', (tester) async {
    await _pump(tester, const Size(900, 420));
    await tester.tap(find.text('4:3'));
    await tester.pump();
    expect(find.text('16:9'), findsOneWidget);
    final vp = tester.getSize(find.byKey(const ValueKey('viewport')));
    expect(vp.width / vp.height, closeTo(16 / 9, 0.01));
    await tester.tap(find.text('16:9'));
    await tester.pump();
    expect(find.text('1:1'), findsOneWidget);
  });

  testWidgets('M09: last template and hidden overlay are restored from settings', (tester) async {
    await _pump(
      tester,
      const Size(400, 860),
      settings: const AppSettings(lastTemplateId: 'golden_spiral', overlayVisible: false),
    );
    expect(find.text('Bật khung'), findsOneWidget);
    // the selected tile is still golden_spiral (dimmed border), toggle back on:
    await tester.tap(find.byKey(const ValueKey('tile_toggle')));
    await tester.pump();
    expect(find.text('Tắt khung'), findsOneWidget);
  });

  testWidgets('selecting a template persists lastTemplateId', (tester) async {
    final (_, repo) = await _pump(tester, const Size(400, 860));
    await tester.tap(find.byKey(const ValueKey('tile_center')));
    await tester.pump();
    expect(repo.value.lastTemplateId, 'center');
    expect(repo.value.overlayVisible, isTrue);
  });

  testWidgets('R03: an orphan photo in the pending folder is adopted on start (banner shown)', (tester) async {
    final dir = await tester.runAsync(() async {
      final d = Directory.systemTemp.createTempSync('cc_pending_');
      File('${d.path}/photo_1_ratio3x4.jpg').writeAsBytesSync([1, 2, 3]);
      return d;
    });
    final (_, repo) = await _pump(
      tester,
      const Size(400, 860),
      processor: PhotoProcessor(pendingDirectory: () async => dir!),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    expect(find.byKey(const ValueKey('pending_banner')), findsOneWidget);
    expect(repo.value.pendingPhotoPath, isNotNull);
    await tester.runAsync(() async => dir!.deleteSync(recursive: true));
  });
}
