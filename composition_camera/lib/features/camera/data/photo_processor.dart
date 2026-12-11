import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import '../domain/capture_aspect.dart';

/// Result of post-processing; owns [path] until saved or discarded.
class ProcessedPhoto {
  const ProcessedPhoto({required this.path, required this.thumbnail, this.raw = false});

  final String path;

  /// Small in-memory JPEG so the gallery thumbnail survives deletion of the
  /// file; null when processing failed.
  final Uint8List? thumbnail;

  /// True when processing failed and [path] is the untouched capture.
  final bool raw;
}

class PhotoProcessingException implements Exception {
  const PhotoProcessingException(this.message);
  final String message;
  @override
  String toString() => message;
}

class GalleryPermissionDenied implements Exception {
  const GalleryPermissionDenied();
  @override
  String toString() => 'Chưa được cấp quyền lưu ảnh vào Thư viện ảnh.';
}

/// Whether the saved front-camera photo must be flipped horizontally.
///
/// [platformMirrorsFront]: iOS (AVFoundation photo connection, default
/// `automaticallyAdjustsVideoMirroring`) returns mirrored front photos;
/// Android CameraX does not. [wantMirrored]: user setting, default false
/// (owner decision Q3: saved photo is NOT mirrored).
bool needsHorizontalFlip({required bool front, required bool platformMirrorsFront, required bool wantMirrored}) =>
    front && (platformMirrorsFront != wantMirrored);

/// Pure pixel pipeline (runs inside an isolate, unit-testable):
/// bake EXIF orientation → optional horizontal flip → center crop to [aspect]
/// in the image's own orientation (3:4 portrait shot, 4:3 landscape shot).
img.Image transformPhoto(img.Image decoded, {required CaptureAspect aspect, required bool flip}) {
  var out = img.bakeOrientation(decoded);
  if (flip) out = img.flipHorizontal(out);
  final r = centerCropRect(out.width, out.height, aspect.ratioForImage(out.width, out.height));
  if (r.width != out.width || r.height != out.height) {
    out = img.copyCrop(out, x: r.x, y: r.y, width: r.width, height: r.height);
  }
  return out;
}

/// Isolate body: writes the processed JPEG into [outDir]. On any failure the
/// raw capture is **moved** into [outDir] instead (photo kept, uncropped), and
/// partial output is removed – no orphan files either way (review R03).
ProcessedPhoto processInto(String sourcePath, String outDir, CaptureAspect aspect, bool flip, int quality) {
  final src = File(sourcePath);
  final stamp = DateTime.now().microsecondsSinceEpoch;
  final outPath = '$outDir${Platform.pathSeparator}photo_${stamp}_${aspect.name}.jpg';
  final out = File(outPath);
  try {
    final decoded = img.decodeImage(src.readAsBytesSync());
    if (decoded == null) throw const PhotoProcessingException('Không đọc được ảnh vừa chụp.');
    final image = transformPhoto(decoded, aspect: aspect, flip: flip);
    out.writeAsBytesSync(img.encodeJpg(image, quality: quality), flush: true);
    final thumb = img.encodeJpg(
      image.width >= image.height ? img.copyResize(image, height: 160) : img.copyResize(image, width: 160),
      quality: 80,
    );
    _deleteQuietly(src);
    return ProcessedPhoto(path: outPath, thumbnail: thumb);
  } on Object {
    _deleteQuietly(out);
    final ext = sourcePath.contains('.') ? sourcePath.substring(sourcePath.lastIndexOf('.')) : '.jpg';
    final rawPath = '$outDir${Platform.pathSeparator}photo_${stamp}_raw$ext';
    try {
      src.renameSync(rawPath);
    } on FileSystemException {
      src.copySync(rawPath); // different volume
      _deleteQuietly(src);
    }
    return ProcessedPhoto(path: rawPath, thumbnail: null, raw: true);
  }
}

void _deleteQuietly(File f) {
  try {
    if (f.existsSync()) f.deleteSync();
  } on FileSystemException {
    // best effort
  }
}

/// Turns the camera's raw capture into the final JPEG and saves it to the
/// system gallery. Always re-encodes so orientation is baked into pixels
/// (review m03).
///
/// Unsaved photos live in a durable app-support folder (`pending/`), not in
/// the OS cache, so they survive restarts until saved or discarded.
class PhotoProcessor {
  const PhotoProcessor({
    this.jpegQuality = 95,
    bool? frontCaptureIsMirrored,
    Future<Directory> Function()? pendingDirectory,
  })  : _frontCaptureIsMirrored = frontCaptureIsMirrored,
        _pendingDirectory = pendingDirectory;

  final int jpegQuality;
  final bool? _frontCaptureIsMirrored;
  final Future<Directory> Function()? _pendingDirectory;

  /// Platform default: only iOS returns mirrored front-camera photos.
  bool get frontCaptureIsMirrored => _frontCaptureIsMirrored ?? defaultTargetPlatform == TargetPlatform.iOS;

  Future<Directory> pendingDirectory() async {
    final custom = _pendingDirectory;
    final dir = custom != null
        ? await custom()
        : Directory('${(await getApplicationSupportDirectory()).path}${Platform.pathSeparator}pending');
    await dir.create(recursive: true);
    return dir;
  }

  /// Unsaved photos, newest first.
  Future<List<String>> pendingFiles() async {
    final dir = await pendingDirectory();
    final files = await dir.list().where((e) => e is File).cast<File>().toList();
    files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return [for (final f in files) f.path];
  }

  /// Processes [sourcePath] into the pending folder and removes the source.
  /// Never throws for pixel errors: falls back to the raw capture.
  Future<ProcessedPhoto> process(String sourcePath, CaptureAspect aspect, {required bool flip}) async {
    final quality = jpegQuality;
    final outDir = (await pendingDirectory()).path;
    return Isolate.run(() => processInto(sourcePath, outDir, aspect, flip, quality));
  }

  /// Saves to the gallery **without** a custom album:
  ///  * iOS 14+: Gal then requests add-only Photos permission (review M05);
  ///  * Android 10+: no permission gate; Android 7–9 uses
  ///    WRITE_EXTERNAL_STORAGE (declared with maxSdkVersion 28) – review M04.
  Future<void> saveToGallery(String path) async {
    if (!await Gal.hasAccess()) {
      final granted = await Gal.requestAccess();
      if (!granted) throw const GalleryPermissionDenied();
    }
    await Gal.putImage(path);
  }

  Future<void> discard(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException {
      // already gone
    }
  }

  Future<bool> exists(String path) => File(path).exists();
}
