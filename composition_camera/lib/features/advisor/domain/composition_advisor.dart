import '../../camera/domain/capture_aspect.dart';

/// Which camera is active (kept independent from the `camera` plugin so the
/// advisor layer has no platform dependency and is unit-testable).
enum LensFacing { back, front, external }

/// Everything an advisor may use to pick a composition.
class AdvisorContext {
  const AdvisorContext({
    required this.lens,
    required this.aspect,
    this.sceneLabels = const [],
  });

  final LensFacing lens;
  final CaptureAspect aspect;

  /// Scene labels with confidence 0..1, e.g. from Google ML Kit Image
  /// Labeling or a TFLite classifier. Empty in the MVP.
  final List<SceneLabel> sceneLabels;
}

class SceneLabel {
  const SceneLabel(this.label, this.confidence);
  final String label;
  final double confidence;
}

class CompositionSuggestion {
  const CompositionSuggestion({
    required this.templateId,
    required this.reason,
    this.confidence = 1.0,
  });

  final String templateId;

  /// Human readable hint shown to the user (Vietnamese).
  final String reason;
  final double confidence;
}

/// Extension point for AI. Implementations:
///  * [RuleBasedAdvisor] – MVP, heuristics on lens + labels.
///  * Phase 2: `MlKitAdvisor` (image labeling + object detection on
///    preview frames), or `TfliteAdvisor` (custom composition model that
///    may also output subject boxes / move hints).
abstract interface class CompositionAdvisor {
  Future<CompositionSuggestion> suggest(AdvisorContext context);
}

/// Phase 2 hook: produces [SceneLabel]s from a preview frame.
abstract interface class SceneLabeler {
  Future<List<SceneLabel>> label(Object frame);
  Future<void> dispose();
}
