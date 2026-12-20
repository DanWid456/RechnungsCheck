import 'package:material_ui/material_ui.dart';

import 'screens/main_shell.dart';
import 'state/app_controller.dart';
import 'theme/app_theme.dart';

class RechnungsCheckApp extends StatelessWidget {
  const RechnungsCheckApp({
    super.key,
    required this.controller,
  });

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'Rechnungs-Check',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.buildLightTheme(),
          builder: (context, child) {
            final mediaQuery = MediaQuery.of(context);
            final currentScale = mediaQuery.textScaler.scale(1.0);
            final effectiveScale =
                (currentScale * controller.textScaleFactor).clamp(0.80, 1.6);
            return MediaQuery(
              data: mediaQuery.copyWith(
                textScaler: TextScaler.linear(effectiveScale),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: MainShell(controller: controller),
        );
      },
    );
  }
}
