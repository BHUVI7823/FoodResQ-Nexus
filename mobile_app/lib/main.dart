import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/theme_manager.dart';
import 'l10n/app_localizations.dart';
import 'providers/admin_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/organization_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/language_selection_screen.dart';
import 'screens/login_screen.dart';
import 'screens/public/public_website_shell.dart';
import 'screens/role_dashboard_router.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settingsProvider = SettingsProvider();
  await settingsProvider.loadSettings();
  final themeManager = ThemeManager();
  await themeManager.loadTheme();
  final authProvider = AuthProvider();
  await authProvider.tryRestoreSession();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settingsProvider),
        ChangeNotifierProvider.value(value: themeManager),
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProvider(create: (_) => OrganizationProvider()),
        ChangeNotifierProvider(create: (_) => AdminProvider()),
      ],
      child: const FoodResQApp(),
    ),
  );
}

class FoodResQApp extends StatelessWidget {
  const FoodResQApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final themeManager = context.watch<ThemeManager>();
    final auth = context.watch<AuthProvider>();

    final Widget homeScreen = auth.isAuthenticated
        ? RoleDashboardRouter.screenForRole(auth.activeRole)
        : (kIsWeb
            ? const PublicWebsiteShell()
            : (settings.languageChosen
                ? const LoginScreen()
                : const LanguageSelectionScreen()));

    return MaterialApp(
      title: 'FoodResQ Nexus',
      debugShowCheckedModeBanner: false,
      locale: settings.locale,
      supportedLocales: const [
        Locale('en'),
        Locale('ta'),
        Locale('te'),
        Locale('kn'),
        Locale('ml'),
      ],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: themeManager.themeMode,
      theme: themeManager.buildTheme(Brightness.light),
      darkTheme: themeManager.buildTheme(Brightness.dark),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(settings.textScale),
          ),
          child: child!,
        );
      },
      home: homeScreen,
    );
  }
}
