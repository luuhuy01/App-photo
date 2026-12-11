import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../advisor/domain/composition_advisor.dart';

enum CameraErrorKind { none, permission, noCamera, runtime }

/// Wraps the `camera` plugin.
///
/// Lifecycle guarantees (review M01):
///  * all open/close operations run **serially** through [_serial];
///  * [pause]/[dispose] bump [_generation] synchronously, so an `open` that is
///    still awaiting the platform notices it became stale, disposes its local
///    controller and never publishes it;
///  * nothing is notified after [dispose].
///
/// Capture guarantees (review M02): while [isCapturing] the lens cannot be
/// switched.
class CameraSession extends ChangeNotifier {
  CameraSession({this.resolution = ResolutionPreset.veryHigh});

  final ResolutionPreset resolution;

  List<CameraDescription> _cameras = const [];
  CameraController? _controller;
  int _cameraIndex = 0;

  Future<void> _queue = Future<void>.value();
  int _generation = 0;
  bool _disposed = false;
  bool _wantRunning = false;
  bool _capturing = false;

  CameraErrorKind _errorKind = CameraErrorKind.none;
  String? _error;

  double minZoom = 1;
  double maxZoom = 1;
  double zoom = 1;
  double _targetZoom = 1;
  double _appliedZoom = 1;
  CameraController? _zoomOwner; // controller with a zoom loop in flight

  FlashMode flashMode = FlashMode.off;

  /// Capture/preview orientation, locked to the UI orientation so the preview
  /// (CameraPreview reads lockedCaptureOrientation) and the saved photo match
  /// what the user sees, in portrait and landscape (owner decision Q1).
  ///
  /// `desired` follows the UI (portrait / landscape) and, in landscape, the
  /// side reported by the device sensor (left/right, updated continuously).
  /// `applied` is what the native camera has confirmed. While they differ the
  /// shutter is blocked, so a photo is never taken mid-rotation (review R02).
  bool _landscapeUi = false;
  DeviceOrientation _appliedOrientation = DeviceOrientation.portraitUp;
  DeviceOrientation? _pendingOrientation;

  DeviceOrientation get appliedOrientation => _appliedOrientation;
  bool get orientationPending => _pendingOrientation != null;

  /// The camera plugin exposes no flash capability query. Front cameras
  /// usually have no flash, so it is disabled there; a rejected command also
  /// disables it for the current lens (review M07).
  bool flashSupported = false;

  CameraController? get controller => _controller;
  bool get isReady => _controller?.value.isInitialized ?? false;
  bool get canSwitch => _cameras.length > 1 && !_capturing;
  bool get isCapturing => _capturing;

  /// Shutter allowed: camera ready, no capture running, orientation settled.
  bool get canCapture => isReady && !_capturing && !orientationPending;
  String? get error => _error;
  CameraErrorKind get errorKind => _errorKind;

  LensFacing get lens => switch (_cameras.isEmpty ? null : _cameras[_cameraIndex].lensDirection) {
        CameraLensDirection.front => LensFacing.front,
        CameraLensDirection.external => LensFacing.external,
        _ => LensFacing.back,
      };

  // ------------------------------------------------------------ lifecycle

  Future<void> start() {
    _wantRunning = true;
    return _serial(() async {
      if (!await _loadCameras()) return;
      final back = _cameras.indexWhere((c) => c.lensDirection == CameraLensDirection.back);
      _cameraIndex = back >= 0 ? back : 0;
      await _openCurrent();
    });
  }

  /// App went to background: close the camera.
  Future<void> pause() {
    _wantRunning = false;
    _generation++; // invalidate any in-flight open
    return _serial(_closeCurrent);
  }

  /// App came back (user may have granted permission in Settings meanwhile).
  Future<void> resume() {
    if (_errorKind == CameraErrorKind.permission || _errorKind == CameraErrorKind.runtime) {
      return retry();
    }
    _wantRunning = true;
    return _serial(() async {
      if (_cameras.isEmpty && !await _loadCameras()) return;
      if (_controller == null) await _openCurrent();
    });
  }

  /// Explicit retry from the error screen ("Thử lại").
  Future<void> retry() {
    _error = null;
    _errorKind = CameraErrorKind.none;
    _wantRunning = true;
    _notify();
    return _serial(() async {
      await _closeCurrent();
      if (_cameras.isEmpty && !await _loadCameras()) return;
      await _openCurrent();
    });
  }

  Future<void> switchCamera() {
    if (!canSwitch) return Future<void>.value();
    return _serial(() async {
      if (_capturing || _cameras.length < 2) return;
      _cameraIndex = (_cameraIndex + 1) % _cameras.length;
      await _closeCurrent();
      await _openCurrent();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _wantRunning = false;
    _generation++;
    final c = _controller;
    _controller = null;
    c?.removeListener(_onControllerValue);
    _queue.whenComplete(() => c?.dispose());
    super.dispose();
  }

  // ------------------------------------------------------------ internals

  Future<T> _serial<T>(Future<T> Function() op) {
    final next = _queue.then((_) => op());
    _queue = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<bool> _loadCameras() async {
    try {
      _cameras = await availableCameras();
    } on CameraException catch (e) {
      _setError(e);
      return false;
    }
    if (_cameras.isEmpty) {
      _errorKind = CameraErrorKind.noCamera;
      _error = 'Không tìm thấy camera trên thiết bị.';
      _notify();
      return false;
    }
    return true;
  }

  Future<void> _closeCurrent() async {
    final c = _controller;
    if (c == null) return;
    _controller = null;
    c.removeListener(_onControllerValue);
    _notify();
    await _discard(c);
  }

  Future<void> _discard(CameraController c) async {
    try {
      await c.dispose();
    } on Object catch (e) {
      debugPrint('camera dispose failed: $e');
    }
  }

  Future<void> _openCurrent() async {
    if (_disposed || !_wantRunning || _cameras.isEmpty || _controller != null) return;
    final gen = _generation;
    bool stale() => _disposed || !_wantRunning || gen != _generation;

    final description = _cameras[_cameraIndex];
    final c = CameraController(
      description,
      resolution,
      enableAudio: false,
      imageFormatGroup: defaultTargetPlatform == TargetPlatform.android
          ? ImageFormatGroup.yuv420
          : ImageFormatGroup.bgra8888,
    );
    try {
      await c.initialize();
      if (stale()) return await _discard(c);
      final orientation = _desiredOrientation(c.value.deviceOrientation);
      await c.lockCaptureOrientation(orientation);
      final minZ = await c.getMinZoomLevel();
      final maxZ = await c.getMaxZoomLevel();
      if (stale()) return await _discard(c);
      final startZoom = 1.0.clamp(minZ, maxZ);
      await c.setZoomLevel(startZoom);

      // Flash: every new controller starts at Off; state is committed only on success.
      var flashOk = description.lensDirection != CameraLensDirection.front;
      if (flashOk) {
        try {
          await c.setFlashMode(FlashMode.off);
        } on CameraException {
          flashOk = false;
        }
      }
      if (stale()) return await _discard(c);

      minZoom = minZ;
      maxZoom = maxZ;
      zoom = _targetZoom = _appliedZoom = startZoom;
      _appliedOrientation = orientation;
      flashMode = FlashMode.off;
      flashSupported = flashOk;
      _error = null;
      _errorKind = CameraErrorKind.none;
      c.addListener(_onControllerValue);
      _controller = c;
    } on CameraException catch (e) {
      await _discard(c);
      if (!stale()) _setError(e);
    } finally {
      _notify();
    }
  }

  /// Runtime errors reported by the platform after init (camera evicted,
  /// permission revoked...) – review M08.
  ///
  /// Also re-syncs the landscape side when the sensor reports a 180° turn.
  void _onControllerValue() {
    final c = _controller;
    if (c == null) return;
    final desc = c.value.errorDescription;
    if (desc != null && _errorKind != CameraErrorKind.runtime) {
      _errorKind = CameraErrorKind.runtime;
      _error = 'Camera bị gián đoạn: $desc';
      // Close exactly the controller that failed – never a replacement opened
      // by a switch/retry queued in between (review R01).
      _serial(() async {
        if (identical(_controller, c)) await _closeCurrent();
      });
      _notify();
      return;
    }
    if (_landscapeUi) _syncOrientation();
  }

  void _setError(CameraException e) {
    final permission = const {
      'CameraAccessDenied',
      'CameraAccessDeniedWithoutPrompt',
      'CameraAccessRestricted',
      'cameraPermission',
    }.contains(e.code);
    _errorKind = permission ? CameraErrorKind.permission : CameraErrorKind.runtime;
    _error = permission
        ? 'Ứng dụng cần quyền Camera để hiển thị khung ngắm. Hãy cấp quyền trong Cài đặt rồi bấm Thử lại.'
        : 'Lỗi camera: ${e.description ?? e.code}';
    _notify();
  }

  // ------------------------------------------------------------ controls

  /// Called by the UI when it switches between portrait and landscape.
  Future<void> setLandscapeUi(bool landscape) {
    _landscapeUi = landscape;
    return _syncOrientation();
  }

  DeviceOrientation _desiredOrientation(DeviceOrientation? sensor) {
    if (!_landscapeUi) return DeviceOrientation.portraitUp;
    if (sensor == DeviceOrientation.landscapeLeft || sensor == DeviceOrientation.landscapeRight) return sensor!;
    final current = _pendingOrientation ?? _appliedOrientation;
    return current == DeviceOrientation.portraitUp ? DeviceOrientation.landscapeLeft : current;
  }

  /// Brings the native lock to the desired orientation. Never runs during a
  /// capture (re-synced when it ends). A failed lock leaves `applied` as is and
  /// is retried on the next orientation/sensor change.
  Future<void> _syncOrientation() {
    final target = _desiredOrientation(_controller?.value.deviceOrientation);
    if (target == (_pendingOrientation ?? _appliedOrientation) || _capturing) return Future<void>.value();
    _pendingOrientation = target;
    _notify();
    return _serial(() async {
      if (_pendingOrientation != target) return; // superseded by a newer target
      final c = _controller;
      try {
        if (c != null) await c.lockCaptureOrientation(target);
        if (identical(c, _controller)) _appliedOrientation = target;
      } on CameraException catch (e) {
        debugPrint('lockCaptureOrientation failed: ${e.code}');
      } finally {
        if (_pendingOrientation == target) _pendingOrientation = null;
        _notify();
      }
    });
  }

  /// Coalesces rapid pinch updates: at most one platform call in flight,
  /// always converging to the latest requested value.
  Future<void> setZoom(double value) async {
    final c = _controller;
    if (c == null) return;
    _targetZoom = value.clamp(minZoom, maxZoom);
    zoom = _targetZoom;
    _notify();
    if (identical(_zoomOwner, c)) return; // loop for this controller will pick it up
    _zoomOwner = c;
    try {
      while (identical(c, _controller)) {
        final t = _targetZoom;
        try {
          await c.setZoomLevel(t);
          if (identical(c, _controller)) _appliedZoom = t;
        } on CameraException catch (e) {
          debugPrint('setZoomLevel failed: ${e.code}');
          if (identical(c, _controller)) {
            zoom = _targetZoom = _appliedZoom; // show what the lens really uses (review R06)
            _notify();
          }
          break;
        }
        if (t == _targetZoom) break;
      }
    } finally {
      if (identical(_zoomOwner, c)) _zoomOwner = null;
    }
  }

  /// Returns an error message for the UI, or null on success.
  Future<String?> cycleFlash() async {
    final c = _controller;
    if (c == null || !flashSupported) return null;
    const order = [FlashMode.off, FlashMode.auto, FlashMode.always, FlashMode.torch];
    final next = order[(order.indexOf(flashMode) + 1) % order.length];
    try {
      await c.setFlashMode(next);
      if (!identical(c, _controller)) return null;
      flashMode = next;
      _notify();
      return null;
    } on CameraException {
      if (!identical(c, _controller)) return null;
      flashSupported = false;
      try {
        await c.setFlashMode(FlashMode.off);
        flashMode = FlashMode.off;
        _notify();
        return 'Camera này không hỗ trợ flash.';
      } on CameraException {
        // Hardware state unknown (torch might still be on): reopen the camera,
        // which resets flash to Off from a clean state (review R05).
        _notify();
        _serial(() async {
          if (!identical(_controller, c)) return;
          await _closeCurrent();
          await _openCurrent();
        });
        return 'Không điều khiển được flash, đang khởi động lại camera.';
      }
    }
  }

  /// [point] normalized 0..1 in preview coordinates.
  Future<void> focusAt(Offset point) async {
    final c = _controller;
    if (c == null) return;
    try {
      if (c.value.focusPointSupported) await c.setFocusPoint(point);
      if (c.value.exposurePointSupported) await c.setExposurePoint(point);
    } on CameraException {
      // focus not supported on this lens – ignore
    }
  }

  /// Captures a photo. Lens switching is blocked until this completes.
  /// Refused while the orientation lock is changing (review R02).
  Future<XFile?> takePicture() async {
    final c = _controller;
    if (c == null || !canCapture || c.value.isTakingPicture) return null;
    _capturing = true;
    _notify();
    try {
      return await c.takePicture();
    } finally {
      _capturing = false;
      _notify();
      _syncOrientation(); // apply a rotation that happened during the capture
    }
  }
}
