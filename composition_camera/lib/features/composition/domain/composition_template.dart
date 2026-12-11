import 'overlay_shape.dart';

enum TemplateCategory { basic, classic, portrait, landscape, food, architecture }

/// A composition template = a named set of normalized overlay shapes.
///
/// Tags are consumed by the CompositionAdvisor to map scene labels
/// (e.g. from an on-device image labeler) to suitable templates.
class CompositionTemplate {
  const CompositionTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.shapes,
    this.tags = const {},
    this.flippable = true,
  });

  final String id;
  final String name;
  final String description;
  final TemplateCategory category;
  final List<OverlayShape> shapes;
  final Set<String> tags;

  /// False when the template is left/right symmetric (quick flip is useless).
  final bool flippable;

  CompositionTemplate mirrored({bool horizontal = false, bool vertical = false}) {
    if (!horizontal && !vertical) return this;
    return CompositionTemplate(
      id: id,
      name: name,
      description: description,
      category: category,
      tags: tags,
      flippable: flippable,
      shapes: [for (final s in shapes) s.mirrored(horizontal: horizontal, vertical: vertical)],
    );
  }

  @override
  bool operator ==(Object other) => other is CompositionTemplate && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
