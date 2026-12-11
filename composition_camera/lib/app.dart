import 'package:material_ui/material_ui.dart';

import 'core/app_theme.dart';
import 'features/advisor/data/rule_based_advisor.dart';
import 'features/camera/presentation/camera_screen.dart';
import 'features/composition/data/settings_repository.dart';
import 'features/composition/data/template_catalog.dart';

class CompositionCameraApp extends StatelessWidget {
  const CompositionCameraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Composition Camera',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: CameraScreen(
        templatesFor: TemplateCatalog.forFrame,
        settingsRepository: SharedPrefsSettingsRepository(),
        advisor: const RuleBasedAdvisor(),
      ),
    );
  }
}
