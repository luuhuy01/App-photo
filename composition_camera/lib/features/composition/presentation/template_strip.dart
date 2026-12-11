import 'package:material_ui/material_ui.dart';

import '../../../core/app_theme.dart';
import '../domain/composition_template.dart';
import 'composition_painter.dart';

/// Horizontal strip of template thumbnails (like the reference app).
///
/// The first tile toggles the overlay on/off **without** losing the selected
/// template (review M09); tapping a template selects it and shows the overlay.
class TemplateStrip extends StatelessWidget {
  const TemplateStrip({
    super.key,
    required this.templates,
    required this.selectedId,
    required this.overlayVisible,
    required this.favoriteIds,
    required this.onSelected,
    required this.onToggleOverlay,
    this.axis = Axis.horizontal,
  });

  /// Horizontal under the viewport in portrait, vertical beside it in landscape.
  final Axis axis;

  final List<CompositionTemplate> templates;
  final String? selectedId;
  final bool overlayVisible;
  final Set<String> favoriteIds;
  final ValueChanged<CompositionTemplate> onSelected;
  final VoidCallback onToggleOverlay;

  @override
  Widget build(BuildContext context) {
    // Favorites first, catalog order otherwise.
    final ordered = [
      ...templates.where((t) => favoriteIds.contains(t.id)),
      ...templates.where((t) => !favoriteIds.contains(t.id)),
    ];
    final horizontal = axis == Axis.horizontal;
    return SizedBox(
      height: horizontal ? 76 : null,
      width: horizontal ? null : 76,
      child: ListView.separated(
        scrollDirection: axis,
        padding: horizontal ? const EdgeInsets.symmetric(horizontal: 12) : const EdgeInsets.symmetric(vertical: 8),
        itemCount: ordered.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 8, height: 8),
        itemBuilder: (context, i) {
          if (i == 0) {
            return _Tile(
              key: const ValueKey('tile_toggle'),
              label: overlayVisible ? 'Tắt khung' : 'Bật khung',
              semantics: overlayVisible ? 'Tắt khung bố cục' : 'Bật lại khung bố cục',
              selected: !overlayVisible,
              onTap: onToggleOverlay,
              child: Icon(overlayVisible ? Icons.grid_off : Icons.grid_on, color: Colors.white70, size: 22),
            );
          }
          final t = ordered[i - 1];
          final isSelected = t.id == selectedId;
          return _Tile(
            key: ValueKey('tile_${t.id}'),
            label: t.name,
            semantics: 'Bố cục ${t.name}',
            selected: isSelected && overlayVisible,
            dimmedSelection: isSelected && !overlayVisible,
            favorite: favoriteIds.contains(t.id),
            onTap: () => onSelected(t),
            child: RepaintBoundary(
              child: CustomPaint(
                painter: CompositionPainter(template: t, style: const OverlayStyle.thumbnail()),
                size: Size.infinite,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.label,
    required this.semantics,
    required this.selected,
    required this.onTap,
    required this.child,
    this.dimmedSelection = false,
    this.favorite = false,
  });

  final String label;
  final String semantics;
  final bool selected;
  final bool dimmedSelection;
  final bool favorite;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final borderColor = selected
        ? AppColors.accent
        : dimmedSelection
            ? AppColors.accent.withValues(alpha: 0.4)
            : Colors.white12;
    return Semantics(
      button: true,
      selected: selected,
      label: semantics,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 60,
          height: 76,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor, width: selected || dimmedSelection ? 2 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                bottom: 16,
                child: Padding(padding: const EdgeInsets.all(5), child: Center(child: child)),
              ),
              Positioned(
                left: 2,
                right: 2,
                bottom: 3,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 10, color: Colors.white),
                ),
              ),
              if (favorite)
                const Positioned(
                  top: 3,
                  right: 3,
                  child: Icon(Icons.favorite, size: 11, color: AppColors.favorite),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
