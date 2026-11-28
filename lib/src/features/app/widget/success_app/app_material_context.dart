import 'package:aniliberty_multiplatform/src/core/navigation/navigation.dart';
import 'package:aniliberty_multiplatform/src/features/app/widget/success_app/app_theme_builder.dart';
import 'package:aniliberty_multiplatform/src/features/settings/settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_navigation_flutter/yx_navigation_flutter.dart';

class AppMaterialContext extends StatelessWidget {
  final RouterConfig<Object> routerConfig;
  final AppLanguage language;
  final AppThemeMode themeMode;

  const AppMaterialContext({
    required this.routerConfig,
    required this.language,
    required this.themeMode,
    super.key,
  });

  @override
  Widget build(BuildContext context) => AppThemeBuilder(
    builder: (lightTheme, darkTheme) => MaterialApp.router(
      routerConfig: routerConfig,
      builder: (context, child) => NavigationConfigProvider(
        defaults: const NavigationDefaults(
          pageFactory: AppMaterialPageFactory<Object?>(),
        ),
        // The YX navigation debug panel still reads the SDK Material theme.
        // Remove this once it migrates to standalone Material.
        // https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui#compatibility-bridge
        // ignore: deprecated_member_use
        child: MaterialUiCompatibilityBridge(
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('en'), Locale('ru')],

      // Theme settings
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: switch (themeMode) {
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark => ThemeMode.dark,
        AppThemeMode.system => ThemeMode.system,
      },

      // TODO(wwwhttpru): add more languages
      locale: switch (language) {
        AppLanguage.en => const Locale('en'),
        AppLanguage.ru => const Locale('ru'),
      },
    ),
  );
}
