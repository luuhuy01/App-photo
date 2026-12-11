import 'dart:typed_data';

import 'package:camera/camera.dart' show FlashMode;
import 'package:material_ui/material_ui.dart';

import '../../../../core/app_theme.dart';
import '../../domain/capture_aspect.dart';

/// Round icon button with a 48dp hit area (review m05) and a smaller visual.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.background = const Color(0x66000000),
    this.size = 40,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final Color background;
  final double size;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: tooltip,
        excludeSemantics: true,
        child: InkResponse(
          onTap: onPressed,
          radius: 26,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(color: background, shape: BoxShape.circle),
                child: Icon(icon, size: size * 0.5, color: enabled ? Colors.white : Colors.white30),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    required this.flashMode,
    required this.flashEnabled,
    required this.aspect,
    required this.aspectEnabled,
    required this.canSwitch,
    required this.onFlash,
    required this.onAspect,
    required this.onSwitch,
    required this.onSettings,
    this.aspectLabel,
    this.axis = Axis.horizontal,
  });

  /// Label shown for the aspect (e.g. "4:3" in landscape); defaults to aspect.label.
  final String? aspectLabel;

  /// Horizontal above the viewport in portrait, vertical beside it in landscape.
  final Axis axis;

  final FlashMode flashMode;
  final bool flashEnabled;
  final CaptureAspect aspect;
  final bool aspectEnabled;
  final bool canSwitch;
  final VoidCallback onFlash;
  final VoidCallback onAspect;
  final VoidCallback onSwitch;
  final VoidCallback onSettings;

  (IconData, String) get _flash => switch (flashMode) {
        FlashMode.off => (Icons.flash_off, 'Flash: tắt'),
        FlashMode.auto => (Icons.flash_auto, 'Flash: tự động'),
        FlashMode.always => (Icons.flash_on, 'Flash: luôn bật'),
        FlashMode.torch => (Icons.highlight, 'Flash: đèn pin'),
      };

  @override
  Widget build(BuildContext context) {
    final (flashIcon, flashLabel) = _flash;
    final label = aspectLabel ?? aspect.label;
    return Padding(
      padding: axis == Axis.horizontal
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
          : const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Flex(
        direction: axis,
        children: [
          RoundIconButton(
            icon: flashEnabled ? flashIcon : Icons.flash_off,
            tooltip: flashEnabled ? flashLabel : 'Flash không khả dụng',
            onPressed: flashEnabled ? onFlash : null,
          ),
          RoundIconButton(icon: Icons.tune, tooltip: 'Tuỳ chỉnh khung', onPressed: onSettings),
          const Spacer(),
          Semantics(
            button: true,
            enabled: aspectEnabled,
            label: 'Tỉ lệ khung hình $label',
            excludeSemantics: true,
            child: InkWell(
              onTap: aspectEnabled ? onAspect : null,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    border: Border.all(color: aspectEnabled ? Colors.white70 : Colors.white24),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(label, style: const TextStyle(fontSize: 12)),
                ),
              ),
            ),
          ),
          const Spacer(),
          const SizedBox(width: 48, height: 48),
          RoundIconButton(
            icon: Icons.cameraswitch_outlined,
            tooltip: 'Đổi camera trước/sau',
            onPressed: canSwitch ? onSwitch : null,
          ),
        ],
      ),
    );
  }
}

/// Zoom chips (.5 / 1 / 2 / 3) limited to what the lens supports.
class ZoomSelector extends StatelessWidget {
  const ZoomSelector({
    super.key,
    required this.min,
    required this.max,
    required this.current,
    required this.onSelected,
  });

  final double min;
  final double max;
  final double current;
  final ValueChanged<double> onSelected;

  static List<double> presetsFor(double min, double max) =>
      const [0.5, 1.0, 2.0, 3.0].where((z) => z >= min - 0.01 && z <= max + 0.01).toList();

  static String format(double z) {
    final s = z == z.roundToDouble() ? z.toStringAsFixed(0) : z.toStringAsFixed(1);
    return s.startsWith('0') ? s.substring(1) : s;
  }

  @override
  Widget build(BuildContext context) {
    final presets = presetsFor(min, max);
    if (presets.length < 2) return const SizedBox.shrink();
    final active = presets.lastWhere((p) => p <= current + 0.05, orElse: () => presets.first);
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(24)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final p in presets)
            Semantics(
              button: true,
              selected: p == active,
              label: 'Zoom ${format(p)}x',
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelected(p),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p == active ? Colors.black54 : Colors.transparent,
                      ),
                      child: Text(
                        p == active
                            ? '${format((current - p).abs() > 0.05 ? current : p)}x'
                            : format(p),
                        style: TextStyle(
                          fontSize: 11,
                          color: p == active ? AppColors.accent : Colors.white,
                          fontWeight: p == active ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ShutterBar extends StatelessWidget {
  const ShutterBar({
    super.key,
    required this.thumbnail,
    required this.busy,
    required this.onShutter,
    required this.onAdvisor,
    required this.onFlipTemplate,
    this.axis = Axis.horizontal,
  });

  final Axis axis;
  final Uint8List? thumbnail;
  final bool busy;
  final VoidCallback? onShutter;
  final VoidCallback onAdvisor;
  final VoidCallback? onFlipTemplate;

  @override
  Widget build(BuildContext context) {
    final enabled = onShutter != null && !busy;
    return Padding(
      padding: axis == Axis.horizontal
          ? const EdgeInsets.fromLTRB(20, 12, 12, 12)
          : const EdgeInsets.fromLTRB(12, 20, 12, 12),
      child: Flex(
        direction: axis,
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: thumbnail == null
                ? const SizedBox.shrink()
                : ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(thumbnail!, fit: BoxFit.cover, gaplessPlayback: true),
                  ),
          ),
          const Spacer(),
          Semantics(
            button: true,
            enabled: enabled,
            label: 'Chụp ảnh',
            excludeSemantics: true,
            child: GestureDetector(
              key: const ValueKey('shutter'),
              onTap: enabled ? onShutter : null,
              child: Container(
                width: 72,
                height: 72,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: enabled ? Colors.white : Colors.white38,
                  ),
                ),
              ),
            ),
          ),
          const Spacer(),
          RoundIconButton(icon: Icons.flip, tooltip: 'Lật khung', onPressed: onFlipTemplate),
          RoundIconButton(
            key: const ValueKey('advisor'),
            icon: Icons.lightbulb_outline,
            tooltip: 'Gợi ý bố cục',
            onPressed: onAdvisor,
          ),
        ],
      ),
    );
  }
}

/// Shown when a photo was captured but could not be saved (review M03).
class PendingPhotoBanner extends StatelessWidget {
  const PendingPhotoBanner({super.key, required this.busy, required this.onRetry, required this.onDiscard});

  final bool busy;
  final VoidCallback onRetry;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('pending_banner'),
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(color: const Color(0xFF3A2A12), borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.accent, size: 20),
          const SizedBox(width: 8),
          const Expanded(child: Text('Có ảnh chưa được lưu (hoặc chưa xác nhận đã lưu).', style: TextStyle(fontSize: 13))),
          TextButton(onPressed: busy ? null : onDiscard, child: const Text('Bỏ ảnh')),
          TextButton(onPressed: busy ? null : onRetry, child: const Text('Thử lại')),
        ],
      ),
    );
  }
}
