import 'dart:async';

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:composition_camera/features/advisor/domain/composition_advisor.dart';
import 'package:composition_camera/features/camera/data/camera_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

/// Scriptable fake of the camera platform (official testing seam of the plugin).
class FakeCameraPlatform extends CameraPlatform with MockPlatformInterfaceMixin {
  FakeCameraPlatform({this.cameras = _defaultCameras});

  static const _defaultCameras = [
    CameraDescription(name: 'back', lensDirection: CameraLensDirection.back, sensorOrientation: 90),
    CameraDescription(name: 'front', lensDirection: CameraLensDirection.front, sensorOrientation: 270),
  ];

  final List<CameraDescription> cameras;
  int _nextId = 1;
  final created = <int, String>{};
  final disposed = <int>{};
  final flashCalls = <FlashMode>[];
  final zoomCalls = <double>[];

  /// When set, initializeCamera waits for it (simulates slow native init).
  Completer<void>? initGate;
  CameraException? initError;
  bool rejectFlash = false;
  bool rejectFlashOff = false;
  bool rejectZoom = false;
  Completer<void>? lockGate;
  final lockCalls = <DeviceOrientation>[];
  Completer<XFile>? pictureGate;

  final _initialized = StreamController<CameraInitializedEvent>.broadcast();
  final _errors = StreamController<CameraErrorEvent>.broadcast();
  final _orientation = StreamController<DeviceOrientationChangedEvent>.broadcast();

  void emitSensor(DeviceOrientation o) => _orientation.add(DeviceOrientationChangedEvent(o));

  int get liveControllers => created.keys.where((id) => !disposed.contains(id)).length;

  void emitError(int id, String description) => _errors.add(CameraErrorEvent(id, description));

  @override
  Future<List<CameraDescription>> availableCameras() async => cameras;

  @override
  Future<int> createCameraWithSettings(CameraDescription d, MediaSettings s) async {
    final id = _nextId++;
    created[id] = d.name;
    return id;
  }

  @override
  Future<void> initializeCamera(int cameraId, {ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown}) async {
    if (initGate != null) await initGate!.future;
    if (initError != null) throw initError!;
    _initialized.add(CameraInitializedEvent(cameraId, 1920, 1440, ExposureMode.auto, true, FocusMode.auto, true));
  }

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) =>
      _initialized.stream.where((e) => e.cameraId == cameraId);

  @override
  Stream<CameraErrorEvent> onCameraError(int cameraId) => _errors.stream.where((e) => e.cameraId == cameraId);

  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() => _orientation.stream;

  @override
  Future<void> lockCaptureOrientation(int cameraId, DeviceOrientation orientation) async {
    if (lockGate != null) await lockGate!.future;
    lockCalls.add(orientation);
  }

  @override
  Future<double> getMinZoomLevel(int cameraId) async => 0.5;

  @override
  Future<double> getMaxZoomLevel(int cameraId) async => 8;

  @override
  Future<void> setZoomLevel(int cameraId, double zoom) async {
    if (rejectZoom) throw CameraException('zoom', 'rejected');
    zoomCalls.add(zoom);
  }

  @override
  Future<void> setFlashMode(int cameraId, FlashMode mode) async {
    if (rejectFlash && mode != FlashMode.off) throw CameraException('flash', 'unsupported');
    if (rejectFlashOff && mode == FlashMode.off) throw CameraException('flash', 'off failed');
    flashCalls.add(mode);
  }

  @override
  Future<XFile> takePicture(int cameraId) => pictureGate?.future ?? Future.value(XFile('/tmp/p.jpg'));

  @override
  Future<void> dispose(int cameraId) async => disposed.add(cameraId);
}

Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeCameraPlatform fake;

  setUp(() {
    fake = FakeCameraPlatform();
    CameraPlatform.instance = fake;
  });

  test('start opens the back camera with zoom 1 and flash off', () async {
    final s = CameraSession();
    await s.start();
    expect(s.isReady, isTrue);
    expect(s.lens, LensFacing.back);
    expect(s.zoom, 1.0);
    expect(s.flashSupported, isTrue);
    expect(fake.flashCalls, [FlashMode.off]);
    s.dispose();
  });

  test('M01: pause while init is pending never publishes the controller', () async {
    fake.initGate = Completer<void>();
    final s = CameraSession();
    final started = s.start();
    await settle();
    final paused = s.pause(); // app goes to background mid-init
    fake.initGate!.complete();
    await started;
    await paused;
    expect(s.controller, isNull);
    expect(fake.liveControllers, 0, reason: 'stale controller must be disposed');

    fake.initGate = null;
    await s.resume();
    expect(s.isReady, isTrue);
    expect(fake.liveControllers, 1);
    s.dispose();
  });

  test('M01: dispose while init is pending does not notify or leak', () async {
    fake.initGate = Completer<void>();
    final s = CameraSession();
    var notified = 0;
    s.addListener(() => notified++);
    unawaited(s.start());
    await settle();
    final before = notified;
    s.dispose();
    fake.initGate!.complete();
    await settle();
    expect(notified, before);
    expect(fake.liveControllers, 0);
  });

  test('rapid switch calls are serialized: exactly one live controller', () async {
    final s = CameraSession();
    await s.start();
    final a = s.switchCamera();
    final b = s.switchCamera();
    final c = s.switchCamera();
    await Future.wait([a, b, c]);
    expect(fake.liveControllers, 1);
    expect(s.lens, LensFacing.front); // back → front → back → front
    s.dispose();
  });

  test('M02: cannot switch camera while a capture is in flight', () async {
    final s = CameraSession();
    await s.start();
    fake.pictureGate = Completer<XFile>();
    final shot = s.takePicture();
    await settle();
    expect(s.isCapturing, isTrue);
    expect(s.canSwitch, isFalse);
    await s.switchCamera();
    expect(s.lens, LensFacing.back);
    fake.pictureGate!.complete(XFile('/tmp/x.jpg'));
    expect((await shot)?.path, '/tmp/x.jpg');
    expect(s.canSwitch, isTrue);
    s.dispose();
  });

  test('M07: front camera has flash disabled; rejected flash disables it', () async {
    final s = CameraSession();
    await s.start();
    await s.switchCamera();
    expect(s.lens, LensFacing.front);
    expect(s.flashSupported, isFalse);
    expect(await s.cycleFlash(), isNull);

    await s.switchCamera(); // back again
    fake.rejectFlash = true;
    final msg = await s.cycleFlash();
    expect(msg, isNotNull);
    expect(s.flashSupported, isFalse);
    expect(s.flashMode, FlashMode.off);
    s.dispose();
  });

  test('M08: permission error is reported and retry recovers', () async {
    fake.initError = CameraException('CameraAccessDenied', 'denied');
    final s = CameraSession();
    await s.start();
    expect(s.errorKind, CameraErrorKind.permission);
    expect(s.isReady, isFalse);
    fake.initError = null;
    await s.retry();
    expect(s.errorKind, CameraErrorKind.none);
    expect(s.isReady, isTrue);
    s.dispose();
  });

  test('M08: runtime camera error closes the controller and shows an error', () async {
    final s = CameraSession();
    await s.start();
    final id = fake.created.keys.last;
    fake.emitError(id, 'camera evicted');
    await settle();
    expect(s.errorKind, CameraErrorKind.runtime);
    expect(s.controller, isNull);
    await s.retry();
    expect(s.isReady, isTrue);
    s.dispose();
  });

  test('zoom requests are clamped and coalesced', () async {
    final s = CameraSession();
    await s.start();
    fake.zoomCalls.clear();
    unawaited(s.setZoom(2));
    unawaited(s.setZoom(3));
    unawaited(s.setZoom(100));
    await settle();
    expect(s.zoom, 8);
    expect(fake.zoomCalls.last, 8);
    expect(fake.zoomCalls.length, lessThanOrEqualTo(2));
    s.dispose();
  });

  test('R01: a stale runtime error never closes the controller opened by a later switch', () async {
    final s = CameraSession();
    await s.start();
    final oldId = fake.created.keys.last;
    // Hold the queue with a slow orientation change, then queue a switch.
    fake.lockGate = Completer<void>();
    final rot = s.setLandscapeUi(true);
    final sw = s.switchCamera();
    await settle();
    fake.emitError(oldId, 'evicted'); // error from the OLD controller, close queued after the switch
    await settle();
    fake.lockGate!.complete();
    fake.lockGate = null;
    await rot;
    await sw;
    await settle();
    final newId = fake.created.keys.last;
    expect(newId, isNot(oldId));
    expect(fake.disposed.contains(newId), isFalse, reason: 'replacement must stay open');
    expect(s.isReady, isTrue);
    expect(s.errorKind, CameraErrorKind.none);
    s.dispose();
  });

  test('R02: landscape follows the sensor side and re-locks on a 180° turn', () async {
    final s = CameraSession();
    await s.start();
    expect(fake.lockCalls.last, DeviceOrientation.portraitUp);
    fake.emitSensor(DeviceOrientation.landscapeRight);
    await settle();
    await s.setLandscapeUi(true);
    await settle();
    expect(s.appliedOrientation, DeviceOrientation.landscapeRight);
    fake.emitSensor(DeviceOrientation.landscapeLeft); // rotate 180° while staying landscape
    await settle();
    expect(s.appliedOrientation, DeviceOrientation.landscapeLeft);
    expect(fake.lockCalls.last, DeviceOrientation.landscapeLeft);
    await s.setLandscapeUi(false);
    await settle();
    expect(s.appliedOrientation, DeviceOrientation.portraitUp);
    s.dispose();
  });

  test('R02: shutter is refused while the orientation lock is pending', () async {
    final s = CameraSession();
    await s.start();
    fake.lockGate = Completer<void>();
    unawaited(s.setLandscapeUi(true));
    await settle();
    expect(s.orientationPending, isTrue);
    expect(s.canCapture, isFalse);
    expect(await s.takePicture(), isNull);
    fake.lockGate!.complete();
    fake.lockGate = null;
    await settle();
    expect(s.canCapture, isTrue);
    expect(await s.takePicture(), isNotNull);
    s.dispose();
  });

  test('R02: rotation during a capture is applied after the capture', () async {
    final s = CameraSession();
    await s.start();
    fake.pictureGate = Completer<XFile>();
    final shot = s.takePicture();
    await settle();
    await s.setLandscapeUi(true);
    expect(s.appliedOrientation, DeviceOrientation.portraitUp, reason: 'not changed mid-capture');
    fake.pictureGate!.complete(XFile('/tmp/y.jpg'));
    await shot;
    await settle();
    expect(s.appliedOrientation, DeviceOrientation.landscapeLeft);
    s.dispose();
  });

  test('R05: if even flash Off fails, the camera is reopened', () async {
    final s = CameraSession();
    await s.start();
    final before = fake.created.length;
    fake.rejectFlash = true;
    fake.rejectFlashOff = true;
    final msg = await s.cycleFlash();
    expect(msg, contains('khởi động lại'));
    fake.rejectFlashOff = false;
    await settle();
    expect(fake.created.length, before + 1);
    expect(s.isReady, isTrue);
    expect(s.flashMode, FlashMode.off);
    s.dispose();
  });

  test('R06: rejected zoom reverts the UI to the last applied value', () async {
    final s = CameraSession();
    await s.start();
    await s.setZoom(2);
    expect(s.zoom, 2);
    fake.rejectZoom = true;
    await s.setZoom(5);
    await settle();
    expect(s.zoom, 2);
    s.dispose();
  });
}
