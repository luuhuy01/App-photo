import 'dart:io';

import 'package:composition_camera/features/camera/data/photo_processor.dart';
import 'package:composition_camera/features/camera/domain/capture_aspect.dart';
import 'package:composition_camera/features/composition/data/settings_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// w x h image: red pixel at top-left, everything else white.
img.Image marker(int w, int h) {
  final im = img.Image(width: w, height: h);
  img.fill(im, color: img.ColorRgb8(255, 255, 255));
  im.setPixelRgb(0, 0, 255, 0, 0);
  return im;
}

bool isRed(img.Pixel p) => p.r > 200 && p.g < 50 && p.b < 50;

void main() {
  group('transformPhoto', () {
    test('portrait 3:4 image + 3:4 aspect: unchanged, red stays top-left', () {
      final out = transformPhoto(marker(30, 40), aspect: CaptureAspect.ratio3x4, flip: false);
      expect((out.width, out.height), (30, 40));
      expect(isRed(out.getPixel(0, 0)), isTrue);
    });

    test('M06/Q3: flip moves red to top-right', () {
      final out = transformPhoto(marker(30, 40), aspect: CaptureAspect.ratio3x4, flip: true);
      expect(isRed(out.getPixel(29, 0)), isTrue);
      expect(isRed(out.getPixel(0, 0)), isFalse);
    });

    test('EXIF orientation 6 (rotate 90° CW) is baked before cropping', () {
      final land = img.Image(width: 40, height: 30);
      img.fill(land, color: img.ColorRgb8(255, 255, 255));
      land.setPixelRgb(0, 29, 255, 0, 0); // bottom-left in sensor space
      land.exif.imageIfd.orientation = 6;
      final out = transformPhoto(land, aspect: CaptureAspect.ratio3x4, flip: false);
      expect((out.width, out.height), (30, 40));
      expect(isRed(out.getPixel(0, 0)), isTrue, reason: 'bottom-left rotates to top-left');
    });

    test('Q1: landscape shot is cropped to 4:3 (not 3:4)', () {
      final out = transformPhoto(marker(1600, 900), aspect: CaptureAspect.ratio3x4, flip: false);
      expect((out.width, out.height), (1200, 900));
    });

    test('Q1: landscape 16:9 shot with 9:16 aspect keeps 16:9', () {
      final out = transformPhoto(marker(1600, 900), aspect: CaptureAspect.ratio9x16, flip: false);
      expect((out.width, out.height), (1600, 900));
    });

    test('1:1 crop is centered', () {
      final out = transformPhoto(marker(30, 40), aspect: CaptureAspect.ratio1x1, flip: false);
      expect((out.width, out.height), (30, 30));
    });
  });

  group('Q3 front-camera mirror policy', () {
    test('iOS (mirrored capture) + not-mirrored wanted → flip', () {
      expect(needsHorizontalFlip(front: true, platformMirrorsFront: true, wantMirrored: false), isTrue);
    });
    test('Android (raw capture) + not-mirrored wanted → no flip', () {
      expect(needsHorizontalFlip(front: true, platformMirrorsFront: false, wantMirrored: false), isFalse);
    });
    test('user wants mirrored selfies: flip only on Android', () {
      expect(needsHorizontalFlip(front: true, platformMirrorsFront: false, wantMirrored: true), isTrue);
      expect(needsHorizontalFlip(front: true, platformMirrorsFront: true, wantMirrored: true), isFalse);
    });
    test('back camera is never flipped', () {
      expect(needsHorizontalFlip(front: false, platformMirrorsFront: true, wantMirrored: true), isFalse);
    });
    test('processor platform default can be overridden', () {
      expect(const PhotoProcessor(frontCaptureIsMirrored: true).frontCaptureIsMirrored, isTrue);
      expect(const PhotoProcessor(frontCaptureIsMirrored: false).frontCaptureIsMirrored, isFalse);
    });
  });

  group('AppSettings', () {
    test('round-trips through json', () {
      const s = AppSettings(
        favoriteIds: {'thirds', 'portrait'},
        lastTemplateId: 'golden_spiral',
        overlayVisible: false,
        flipH: true,
        overlayOpacity: 0.5,
        mirrorFrontPhotos: true,
        pendingPhotoPath: '/a.jpg',
      );
      final r = AppSettings.fromJson(s.toJson());
      expect(r.favoriteIds, s.favoriteIds);
      expect(r.lastTemplateId, 'golden_spiral');
      expect(r.overlayVisible, isFalse);
      expect(r.flipH, isTrue);
      expect(r.overlayOpacity, 0.5);
      expect(r.mirrorFrontPhotos, isTrue);
      expect(r.pendingPhotoPath, '/a.jpg');
    });

    test('M09: corrupted data falls back to defaults field by field', () {
      final r = AppSettings.fromJson({
        'favorites': [1, 'thirds', null],
        'last': 42,
        'visible': 'yes',
        'opacity': 7,
      });
      expect(r.favoriteIds, {'thirds'});
      expect(r.lastTemplateId, isNull);
      expect(r.overlayVisible, isTrue);
      expect(r.overlayOpacity, 1.0);
      expect(AppSettings.fromJson('garbage').overlayVisible, isTrue);
    });

    test('default front photo policy is NOT mirrored (owner Q3)', () {
      expect(const AppSettings().mirrorFrontPhotos, isFalse);
    });

    test('clearPending removes the pending path', () {
      const s = AppSettings(pendingPhotoPath: '/x.jpg');
      expect(s.copyWith(clearPending: true).pendingPhotoPath, isNull);
      expect(s.copyWith(flipH: true).pendingPhotoPath, '/x.jpg');
    });
  });

  group('R03 processInto (durable pending folder, no orphans)', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('cc_test_'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('success: processed JPEG in outDir, source removed, thumbnail present', () {
      final src = File('${tmp.path}/cap.jpg')..writeAsBytesSync(img.encodeJpg(marker(300, 400)));
      final out = Directory('${tmp.path}/pending')..createSync();
      final r = processInto(src.path, out.path, CaptureAspect.ratio1x1, false, 90);
      expect(r.raw, isFalse);
      expect(r.thumbnail, isNotNull);
      expect(src.existsSync(), isFalse);
      expect(out.listSync().length, 1);
      final saved = img.decodeJpg(File(r.path).readAsBytesSync())!;
      expect((saved.width, saved.height), (300, 300));
    });

    test('undecodable capture: raw file moved into outDir, nothing left behind', () {
      final src = File('${tmp.path}/broken.jpg')..writeAsBytesSync([1, 2, 3, 4]);
      final out = Directory('${tmp.path}/pending')..createSync();
      final r = processInto(src.path, out.path, CaptureAspect.ratio3x4, false, 90);
      expect(r.raw, isTrue);
      expect(r.thumbnail, isNull);
      expect(src.existsSync(), isFalse);
      expect(out.listSync().map((e) => e.path), [r.path]);
      expect(File(r.path).readAsBytesSync(), [1, 2, 3, 4]);
    });

    test('pendingFiles lists newest first', () async {
      final dir = Directory('${tmp.path}/p');
      final proc = PhotoProcessor(pendingDirectory: () async => dir);
      await proc.pendingDirectory();
      File('${dir.path}/a.jpg').writeAsStringSync('a');
      final b = File('${dir.path}/b.jpg')..writeAsStringSync('b');
      b.setLastModifiedSync(DateTime.now().add(const Duration(minutes: 1)));
      expect((await proc.pendingFiles()).first.split(RegExp(r'[\\/]')).last, 'b.jpg');
    });
  });
}
