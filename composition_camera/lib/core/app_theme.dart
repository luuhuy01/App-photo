import 'package:material_ui/material_ui.dart';

class AppColors {
  AppColors._();
  static const background = Color(0xFF000000);
  static const surface = Color(0xFF1C1C1E);
  static const accent = Color(0xFFE8C26B); // warm yellow like the active zoom chip
  static const favorite = Color(0xFF8FA36B); // olive green like the heart button
  static const overlay = Color(0xFFFFFFFF);
}

class AppTheme {
  AppTheme._();

  static ThemeData get dark => ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.accent,
          surface: AppColors.surface,
        ),
        snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      );
}
