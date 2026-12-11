import '../../composition/data/template_catalog.dart';
import '../../composition/domain/composition_template.dart';
import '../domain/composition_advisor.dart';

/// MVP advisor: deterministic heuristics. Matches scene labels against
/// template tags; falls back on lens direction, then rule of thirds.
class RuleBasedAdvisor implements CompositionAdvisor {
  const RuleBasedAdvisor({this.minConfidence = 0.5, List<CompositionTemplate>? templates})
      : _templates = templates;

  final double minConfidence;
  final List<CompositionTemplate>? _templates;

  List<CompositionTemplate> get templates => _templates ?? TemplateCatalog.all;

  @override
  Future<CompositionSuggestion> suggest(AdvisorContext context) async {
    final labels = context.sceneLabels.where((l) => l.confidence >= minConfidence).toList()
      ..sort((a, b) => b.confidence.compareTo(a.confidence));

    if (labels.isNotEmpty) {
      CompositionTemplate? best;
      var bestScore = 0.0;
      for (final t in templates) {
        var score = 0.0;
        for (final l in labels) {
          if (t.tags.contains(l.label.toLowerCase())) score += l.confidence;
        }
        if (score > bestScore) {
          bestScore = score;
          best = t;
        }
      }
      if (best != null) {
        final top = labels.first.label;
        return CompositionSuggestion(
          templateId: best.id,
          reason: 'Phát hiện "$top" → gợi ý bố cục ${best.name}. ${best.description}',
          confidence: (bestScore / labels.length).clamp(0.0, 1.0),
        );
      }
    }

    if (context.lens == LensFacing.front) {
      return const CompositionSuggestion(
        templateId: 'portrait',
        reason: 'Camera trước → gợi ý bố cục Chân dung: mắt nằm trên đường 1/3.',
        confidence: 0.6,
      );
    }

    return const CompositionSuggestion(
      templateId: 'thirds',
      reason: 'Gợi ý mặc định: đặt chủ thể tại giao điểm lưới 1/3.',
      confidence: 0.3,
    );
  }
}
