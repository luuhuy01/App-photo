import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User settings persisted between launches (review M09).
@immutable
class AppSettings {
  const AppSettings({
    this.favoriteIds = const {},
    this.lastTemplateId,
    this.overlayVisible = true,
    this.flipH = false,
    this.flipV = false,
    this.overlayOpacity = 0.9,
    this.mirrorFrontPhotos = false,
    this.pendingPhotoPath,
  });

  final Set<String> favoriteIds;
  final String? lastTemplateId;
  final bool overlayVisible;
  final bool flipH;
  final bool flipV;
  final double overlayOpacity;

  /// Front-camera photo policy. Default false = saved photo is NOT mirrored
  /// (what other people see). Pending confirmation from the product owner.
  final bool mirrorFrontPhotos;

  /// A processed photo that failed to save; offered for retry on next launch.
  final String? pendingPhotoPath;

  AppSettings copyWith({
    Set<String>? favoriteIds,
    String? lastTemplateId,
    bool? overlayVisible,
    bool? flipH,
    bool? flipV,
    double? overlayOpacity,
    bool? mirrorFrontPhotos,
    String? pendingPhotoPath,
    bool clearPending = false,
  }) =>
      AppSettings(
        favoriteIds: favoriteIds ?? this.favoriteIds,
        lastTemplateId: lastTemplateId ?? this.lastTemplateId,
        overlayVisible: overlayVisible ?? this.overlayVisible,
        flipH: flipH ?? this.flipH,
        flipV: flipV ?? this.flipV,
        overlayOpacity: overlayOpacity ?? this.overlayOpacity,
        mirrorFrontPhotos: mirrorFrontPhotos ?? this.mirrorFrontPhotos,
        pendingPhotoPath: clearPending ? null : (pendingPhotoPath ?? this.pendingPhotoPath),
      );

  Map<String, Object?> toJson() => {
        'v': 1,
        'favorites': favoriteIds.toList(),
        'last': lastTemplateId,
        'visible': overlayVisible,
        'flipH': flipH,
        'flipV': flipV,
        'opacity': overlayOpacity,
        'mirrorFront': mirrorFrontPhotos,
        'pending': pendingPhotoPath,
      };

  /// Tolerant parser: any malformed field falls back to its default.
  factory AppSettings.fromJson(Object? json) {
    if (json is! Map) return const AppSettings();
    T? pick<T>(String k) => json[k] is T ? json[k] as T : null;
    final fav = json['favorites'];
    final opacity = pick<num>('opacity')?.toDouble();
    return AppSettings(
      favoriteIds: fav is List ? fav.whereType<String>().toSet() : const {},
      lastTemplateId: pick<String>('last'),
      overlayVisible: pick<bool>('visible') ?? true,
      flipH: pick<bool>('flipH') ?? false,
      flipV: pick<bool>('flipV') ?? false,
      overlayOpacity: (opacity == null || opacity.isNaN) ? 0.9 : opacity.clamp(0.2, 1.0),
      mirrorFrontPhotos: pick<bool>('mirrorFront') ?? false,
      pendingPhotoPath: pick<String>('pending'),
    );
  }
}

abstract interface class SettingsRepository {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
}

class SharedPrefsSettingsRepository implements SettingsRepository {
  static const _key = 'app_settings_v1';

  @override
  Future<AppSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      return raw == null ? const AppSettings() : AppSettings.fromJson(jsonDecode(raw));
    } on Object catch (e) {
      debugPrint('settings load failed, using defaults: $e');
      return const AppSettings();
    }
  }

  @override
  Future<void> save(AppSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(settings.toJson()));
    } on Object catch (e) {
      debugPrint('settings save failed: $e'); // never block the camera
    }
  }
}

/// In-memory implementation for tests / previews.
class InMemorySettingsRepository implements SettingsRepository {
  InMemorySettingsRepository([this.value = const AppSettings()]);
  AppSettings value;

  @override
  Future<AppSettings> load() async => value;

  @override
  Future<void> save(AppSettings settings) async => value = settings;
}
