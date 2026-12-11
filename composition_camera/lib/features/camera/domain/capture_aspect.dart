/// Output frame aspect. Defined in portrait (w/h <= 1); the landscape
/// variant is the inverse (3:4 -> 4:3, 9:16 -> 16:9).
enum CaptureAspect {
  ratio3x4('3:4', '4:3', 3 / 4),
  ratio9x16('9:16', '16:9', 9 / 16),
  ratio1x1('1:1', '1:1', 1);

  const CaptureAspect(this.label, this.landscapeLabel, this.portraitRatio);

  final String label;
  final String landscapeLabel;

  /// width / height in portrait orientation.
  final double portraitRatio;

  /// width / height of the visible frame for the given UI orientation.
  double frameRatio({required bool landscape}) => landscape ? 1 / portraitRatio : portraitRatio;

  String labelFor({required bool landscape}) => landscape ? landscapeLabel : label;

  /// Crop ratio for an already-oriented image: follows the image's own
  /// orientation so a landscape shot gets 4:3 and a portrait shot 3:4.
  double ratioForImage(int width, int height) => frameRatio(landscape: width > height);

  CaptureAspect get next => CaptureAspect.values[(index + 1) % CaptureAspect.values.length];
}

/// Center-crop rectangle (in pixels) of an image to [targetRatio] (w/h).
({int x, int y, int width, int height}) centerCropRect(int width, int height, double targetRatio) {
  final current = width / height;
  if ((current - targetRatio).abs() < 0.001) {
    return (x: 0, y: 0, width: width, height: height);
  }
  if (current > targetRatio) {
    // too wide -> trim left/right
    final w = (height * targetRatio).round();
    return (x: ((width - w) / 2).round(), y: 0, width: w, height: height);
  }
  // too tall -> trim top/bottom
  final h = (width / targetRatio).round();
  return (x: 0, y: ((height - h) / 2).round(), width: width, height: h);
}

/// Maps a point inside the visible (center-cropped) frame back to normalized
/// coordinates of the full preview. Both ratios are w/h as displayed.
({double x, double y}) frameToPreviewPoint({
  required double x,
  required double y,
  required double frameRatio,
  required double previewRatio,
}) {
  var px = x;
  var py = y;
  if (previewRatio > frameRatio) {
    px = 0.5 + (x - 0.5) * frameRatio / previewRatio;
  } else {
    py = 0.5 + (y - 0.5) * previewRatio / frameRatio;
  }
  return (x: px.clamp(0.0, 1.0), y: py.clamp(0.0, 1.0));
}
