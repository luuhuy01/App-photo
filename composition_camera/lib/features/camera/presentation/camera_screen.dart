import 'package:app_settings/app_settings.dart' as sys;
import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_theme.dart';
import '../../advisor/domain/composition_advisor.dart';
import '../../composition/data/settings_repository.dart';
import '../../composition/domain/composition_template.dart';
import '../../composition/presentation/composition_painter.dart';
import '../../composition/presentation/template_strip.dart';
import '../data/camera_session.dart';
import '../data/photo_processor.dart';
import '../domain/capture_aspect.dart';
import 'widgets/camera_controls.dart';

/// Builds the template list for a frame ratio (width / height).
typedef TemplatesForFrame = List<CompositionTemplate> Function(double frameRatio);

class CameraScreen extends StatefulWidget {
  const CameraScreen({
    super.key,
    required this.templatesFor,
    required this.settingsRepository,
    required this.advisor,
    this.session,
    this.photoProcessor = const PhotoProcessor(),
  });

  final TemplatesForFrame templatesFor;
  final SettingsRepository settingsRepository;
  final CompositionAdvisor advisor;

  /// Injectable for tests; created (and owned) internally when null.
  final CameraSession? session;
  final PhotoProcessor photoProcessor;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> with WidgetsBindingObserver {
  late final CameraSession _session = widget.session ?? CameraSession();

  AppSettings _settings = const AppSettings();
  String? _templateId;
  CaptureAspect _aspect = CaptureAspect.ratio3x4;
  bool? _landscape;

  /// Path of a processed photo that is not yet in the gallery (review M03).
  String? _pendingPath;

  /// Shutter stays disabled until settings + pending photos are restored (review R03).
  bool _restored = false;
  Uint8List? _thumbnail;
  bool _busy = false; // capture → process → save transaction in progress
  bool _shutterFlash = false;
  double _zoomAtScaleStart = 1;

  // Cache of the displayed (mirrored) template so the painter does not repaint
  // on unrelated rebuilds such as zoom changes (review m02).
  CompositionTemplate? _displayCache;
  Object? _displayKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session.addListener(_onSession);
    _session.start();
    _restoreSettings();
  }

  Future<void> _restoreSettings() async {
    final s = await widget.settingsRepository.load();
    String? pending = s.pendingPhotoPath;
    try {
      if (pending != null && !await widget.photoProcessor.exists(pending)) pending = null;
      // Orphans (app killed between processing and journaling) are adopted
      // one at a time, newest first – never silently deleted or re-saved.
      pending ??= (await widget.photoProcessor.pendingFiles()).firstOrNull;
    } on Object catch (e) {
      debugPrint('pending restore failed: $e');
    }
    if (!mounted) return;
    setState(() {
      _settings = pending == null ? s.copyWith(clearPending: true) : s.copyWith(pendingPhotoPath: pending);
      _templateId = s.lastTemplateId;
      _pendingPath = pending;
      _restored = true;
    });
    if (pending != s.pendingPhotoPath) widget.settingsRepository.save(_settings); // journal adoption/cleanup
  }

  /// Durably records [path] as the pending photo BEFORE trying to save it.
  Future<void> _journalPending(String path) async {
    final next = _settings.copyWith(pendingPhotoPath: path);
    setState(() {
      _pendingPath = path;
      _settings = next;
    });
    await widget.settingsRepository.save(next);
  }

  /// After a save/discard: clear the record and adopt the next orphan, if any.
  Future<void> _clearPendingAndAdoptNext() async {
    String? next;
    try {
      next = (await widget.photoProcessor.pendingFiles()).firstOrNull;
    } on Object {
      next = null;
    }
    if (!mounted) return;
    setState(() => _pendingPath = next);
    _updateSettings(next == null ? _settings.copyWith(clearPending: true) : _settings.copyWith(pendingPhotoPath: next));
  }

  void _updateSettings(AppSettings s) {
    setState(() => _settings = s);
    widget.settingsRepository.save(s);
  }

  void _onSession() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Not on `inactive`: the iOS permission prompt makes the app inactive
    // while the camera is opening.
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _session.pause();
      case AppLifecycleState.resumed:
        _session.resume();
      default:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session.removeListener(_onSession);
    if (widget.session == null) _session.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ derived state

  bool get _isLandscape => _landscape ?? false;

  double get _frameRatio => _aspect.frameRatio(landscape: _isLandscape);

  List<CompositionTemplate> get _templates => widget.templatesFor(_frameRatio);

  /// Selected template for the current frame; unknown/missing id → first (thirds).
  CompositionTemplate? get _template {
    final list = _templates;
    if (list.isEmpty) return null;
    return list.where((t) => t.id == _templateId).firstOrNull ?? list.first;
  }

  CompositionTemplate? get _displayTemplate {
    final t = _template;
    if (t == null || !_settings.overlayVisible) return null;
    // identity, not ==: same id exists for every frame ratio with different geometry
    final key = (identityHashCode(t), _settings.flipH, _settings.flipV);
    if (key != _displayKey) {
      _displayKey = key;
      _displayCache = t.mirrored(horizontal: _settings.flipH, vertical: _settings.flipV);
    }
    return _displayCache;
  }

  bool get _locked => _busy || _session.isCapturing;

  // ---------------------------------------------------------------- actions

  void _selectTemplate(CompositionTemplate t) {
    _templateId = t.id;
    _updateSettings(_settings.copyWith(lastTemplateId: t.id, overlayVisible: true, flipH: false, flipV: false));
  }

  void _toggleOverlay() => _updateSettings(_settings.copyWith(overlayVisible: !_settings.overlayVisible));

  void _toggleFavorite() {
    final t = _template;
    if (t == null) return;
    final next = {..._settings.favoriteIds};
    if (!next.remove(t.id)) next.add(t.id);
    _updateSettings(_settings.copyWith(favoriteIds: next));
  }

  Future<void> _cycleFlash() async {
    final msg = await _session.cycleFlash();
    if (msg != null) _toast(msg);
  }

  /// Suggestion is shown with an explicit "Áp dụng" action instead of
  /// silently replacing the user's choice (review m01).
  Future<void> _askAdvisor() async {
    final suggestion = await widget.advisor.suggest(AdvisorContext(lens: _session.lens, aspect: _aspect));
    if (!mounted) return;
    final match = _templates.where((t) => t.id == suggestion.templateId).firstOrNull;
    if (match == null) return _toast('Chưa có gợi ý phù hợp.');
    final already = match.id == _template?.id && _settings.overlayVisible;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(suggestion.reason),
        duration: const Duration(seconds: 5),
        action: already ? null : SnackBarAction(label: 'Áp dụng', onPressed: () => _selectTemplate(match)),
      ));
  }

  Future<void> _capture() async {
    if (_locked || !_restored || !_session.canCapture || _pendingPath != null) return;
    // Snapshot everything that defines the output BEFORE the first await (review M02).
    final aspect = _aspect;
    final flip = needsHorizontalFlip(
      front: _session.lens == LensFacing.front,
      platformMirrorsFront: widget.photoProcessor.frontCaptureIsMirrored,
      wantMirrored: _settings.mirrorFrontPhotos,
    );

    HapticFeedback.mediumImpact();
    setState(() {
      _busy = true;
      _shutterFlash = true;
    });
    Future.delayed(const Duration(milliseconds: 120), () {
      if (mounted) setState(() => _shutterFlash = false);
    });
    try {
      final file = await _session.takePicture();
      if (file == null) return;
      final photo = await widget.photoProcessor.process(file.path, aspect, flip: flip);
      if (!mounted) return;
      if (photo.thumbnail != null) setState(() => _thumbnail = photo.thumbnail);
      await _journalPending(photo.path);
      if (photo.raw) _toast('Không cắt được ảnh, sẽ lưu ảnh gốc.');
      await _saveOrKeepPending(photo.path);
    } on CameraException catch (e) {
      _toast('Không chụp được: ${e.description ?? e.code}');
    } on Object catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Saves [path]; on failure keeps it as pending (persisted for restart).
  Future<void> _saveOrKeepPending(String path) async {
    try {
      await widget.photoProcessor.saveToGallery(path);
      await widget.photoProcessor.discard(path);
      await _clearPendingAndAdoptNext();
      _toast('Đã lưu ảnh vào Thư viện ảnh.');
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _pendingPath = path);
      _updateSettings(_settings.copyWith(pendingPhotoPath: path));
      _toast(e is GalleryPermissionDenied ? e.toString() : 'Không lưu được ảnh: $e');
    }
  }

  Future<void> _retryPending() async {
    final path = _pendingPath;
    if (path == null || _busy) return;
    setState(() => _busy = true);
    try {
      await _saveOrKeepPending(path);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _discardPending() async {
    final path = _pendingPath;
    if (path == null || _busy) return;
    await widget.photoProcessor.discard(path);
    await _clearPendingAndAdoptNext();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 3)));
  }

  void _showOverlaySettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          void update(AppSettings s) {
            _updateSettings(s);
            setSheet(() {});
          }

          final t = _template;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t?.name ?? 'Không khung', style: Theme.of(ctx).textTheme.titleMedium),
                if (t != null) ...[
                  const SizedBox(height: 4),
                  Text(t.description, style: const TextStyle(color: Colors.white70)),
                ],
                const SizedBox(height: 16),
                const Text('Độ đậm khung'),
                Slider(
                  value: _settings.overlayOpacity,
                  min: 0.2,
                  max: 1,
                  onChanged: (v) => update(_settings.copyWith(overlayOpacity: v)),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      label: const Text('Lật ngang'),
                      selected: _settings.flipH,
                      onSelected: (v) => update(_settings.copyWith(flipH: v)),
                    ),
                    FilterChip(
                      label: const Text('Lật dọc'),
                      selected: _settings.flipV,
                      onSelected: (v) => update(_settings.copyWith(flipV: v)),
                    ),
                  ],
                ),
                const Divider(height: 28),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ảnh camera trước lật gương'),
                  subtitle: const Text(
                      'Tắt (mặc định): ảnh lưu như người khác nhìn thấy. Bật: ảnh lưu giống lúc xem (như soi gương).'),
                  value: _settings.mirrorFrontPhotos,
                  onChanged: (v) => update(_settings.copyWith(mirrorFrontPhotos: v)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final landscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    if (landscape != _landscape) {
      _landscape = landscape;
      // Lock capture orientation to the UI orientation (owner Q1).
      WidgetsBinding.instance.addPostFrameCallback((_) => _session.setLandscapeUi(landscape));
    }

    final t = _template;
    final topBar = TopBar(
      axis: landscape ? Axis.vertical : Axis.horizontal,
      flashMode: _session.flashMode,
      flashEnabled: _session.isReady && _session.flashSupported && !_locked,
      aspect: _aspect,
      aspectLabel: _aspect.labelFor(landscape: landscape),
      aspectEnabled: !_locked,
      canSwitch: _session.canSwitch && !_locked,
      onFlash: _cycleFlash,
      onAspect: () => setState(() => _aspect = _aspect.next),
      onSwitch: _session.switchCamera,
      onSettings: _showOverlaySettings,
    );
    final strip = TemplateStrip(
      axis: landscape ? Axis.vertical : Axis.horizontal,
      templates: _templates,
      selectedId: t?.id,
      overlayVisible: _settings.overlayVisible,
      favoriteIds: _settings.favoriteIds,
      onSelected: _selectTemplate,
      onToggleOverlay: _toggleOverlay,
    );
    final shutter = ShutterBar(
      axis: landscape ? Axis.vertical : Axis.horizontal,
      thumbnail: _thumbnail,
      busy: _locked,
      onShutter: _restored && _session.canCapture && _pendingPath == null ? _capture : null,
      onAdvisor: _askAdvisor,
      onFlipTemplate: t != null && t.flippable && _settings.overlayVisible
          ? () => _updateSettings(_settings.copyWith(flipH: !_settings.flipH))
          : null,
    );
    final pending = _pendingPath == null
        ? null
        : PendingPhotoBanner(busy: _busy, onRetry: _retryPending, onDiscard: _discardPending);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: landscape
            ? Row(
                key: const ValueKey('layout_landscape'),
                children: [
                  topBar,
                  Expanded(
                    child: Column(
                      children: [
                        Expanded(child: Center(child: _buildViewport())),
                        if (pending != null) pending,
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  strip,
                  shutter,
                ],
              )
            : Column(
                key: const ValueKey('layout_portrait'),
                children: [
                  topBar,
                  Expanded(child: Center(child: _buildViewport())),
                  if (pending != null) pending,
                  const SizedBox(height: 10),
                  strip,
                  shutter,
                ],
              ),
      ),
    );
  }

  Widget _buildViewport() {
    final t = _template;
    return AspectRatio(
      key: const ValueKey('viewport'),
      aspectRatio: _frameRatio,
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          onTapUp: (d) => _onTapFocus(d.localPosition, box.biggest),
          onScaleStart: (_) => _zoomAtScaleStart = _session.zoom,
          onScaleUpdate: (d) {
            if (d.pointerCount >= 2) _session.setZoom(_zoomAtScaleStart * d.scale);
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRect(child: _buildPreview()),
              IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: CompositionPainter(
                      template: _displayTemplate,
                      style: OverlayStyle(opacity: _settings.overlayOpacity),
                    ),
                  ),
                ),
              ),
              if (_session.isReady)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 8,
                  child: Center(
                    child: ZoomSelector(
                      min: _session.minZoom,
                      max: _session.maxZoom,
                      current: _session.zoom,
                      onSelected: _session.setZoom,
                    ),
                  ),
                ),
              if (t != null)
                Positioned(
                  right: 4,
                  bottom: 4,
                  child: RoundIconButton(
                    icon: _settings.favoriteIds.contains(t.id) ? Icons.favorite : Icons.favorite_border,
                    background: AppColors.favorite,
                    tooltip: _settings.favoriteIds.contains(t.id) ? 'Bỏ yêu thích bố cục' : 'Yêu thích bố cục',
                    onPressed: _toggleFavorite,
                  ),
                ),
              IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _shutterFlash ? 0.7 : 0,
                  duration: const Duration(milliseconds: 80),
                  child: const ColoredBox(color: Colors.black),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Displayed preview ratio (w/h): the sensor stream is landscape; it is
  /// shown portrait in portrait UI and landscape in landscape UI.
  double? get _previewRatio {
    final c = _session.controller;
    if (c == null || !c.value.isInitialized) return null;
    // Follow the orientation the native camera has actually applied – it is
    // what CameraPreview uses – so a pending rotation never distorts the frame.
    final locked = c.value.lockedCaptureOrientation ?? c.value.deviceOrientation;
    final landscape = locked == DeviceOrientation.landscapeLeft || locked == DeviceOrientation.landscapeRight;
    return landscape ? c.value.aspectRatio : 1 / c.value.aspectRatio;
  }

  Widget _buildPreview() {
    final c = _session.controller;
    final error = _session.error;
    if (error != null) {
      return CameraErrorView(
        message: error,
        showSettings: _session.errorKind == CameraErrorKind.permission,
        onRetry: _session.retry,
      );
    }
    final ratio = _previewRatio;
    if (c == null || ratio == null) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(width: 1000 * ratio, height: 1000, child: CameraPreview(c)),
    );
  }

  void _onTapFocus(Offset local, Size frame) {
    final ratio = _previewRatio;
    if (ratio == null || frame.isEmpty) return;
    final p = frameToPreviewPoint(
      x: local.dx / frame.width,
      y: local.dy / frame.height,
      frameRatio: frame.width / frame.height,
      previewRatio: ratio,
    );
    _session.focusAt(Offset(p.x, p.y));
  }
}

/// Error state with retry and (for permission errors) a shortcut to Settings – review M08.
class CameraErrorView extends StatelessWidget {
  const CameraErrorView({super.key, required this.message, required this.showSettings, required this.onRetry});

  final String message;
  final bool showSettings;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.no_photography_outlined, size: 40, color: Colors.white54),
                const SizedBox(height: 12),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton(onPressed: onRetry, child: const Text('Thử lại')),
                    if (showSettings)
                      OutlinedButton(
                        onPressed: () => sys.AppSettings.openAppSettings(),
                        child: const Text('Mở Cài đặt'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}
