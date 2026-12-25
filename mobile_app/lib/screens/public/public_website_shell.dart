import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/theme_manager.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/modern_ui.dart';
import '../login_screen.dart';
import '../register_screen.dart';
import '../settings_screen.dart';
import 'sections/about_section.dart';
import 'sections/contact_section.dart';
import 'sections/features_section.dart';
import 'sections/hero_section.dart';
import 'sections/how_it_works_section.dart';

class PublicWebsiteShell extends StatefulWidget {
  const PublicWebsiteShell({super.key});

  @override
  State<PublicWebsiteShell> createState() => _PublicWebsiteShellState();
}

class _PublicWebsiteShellState extends State<PublicWebsiteShell> {
  final _scrollController = ScrollController();
  final _api = ApiClient();

  bool _apiConnected = false;
  final _homeKey = GlobalKey();
  final _aboutKey = GlobalKey();
  final _howItWorksKey = GlobalKey();
  final _servicesKey = GlobalKey();
  final _contactKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _checkBackendHealth();
  }

  Future<void> _checkBackendHealth() async {
    try {
      final res = await _api.get('/health');
      if (mounted && res['status'] == 'ok') {
        setState(() => _apiConnected = res['database'] == 'connected');
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollTo(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _goRegister() => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const RegisterScreen()),
      );

  void _goLogin() => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final themeManager = context.watch<ThemeManager>();
    final scheme = Theme.of(context).colorScheme;
    final isDesktop = MediaQuery.of(context).size.width >= 960;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        title: Row(
          children: [
            const BrandLogoMark(size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.appTitle,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Public Food Redistribution Portal',
                    style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (isDesktop) ...[
            TextButton(onPressed: () => _scrollTo(_homeKey), child: const Text('Home')),
            TextButton(onPressed: () => _scrollTo(_aboutKey), child: const Text('About')),
            TextButton(onPressed: () => _scrollTo(_howItWorksKey), child: const Text('How It Works')),
            TextButton(onPressed: () => _scrollTo(_servicesKey), child: const Text('Services')),
            TextButton(onPressed: () => _scrollTo(_contactKey), child: const Text('Contact')),
            const SizedBox(width: 6),
          ],
          IconButton(
            tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
            icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            onPressed: () => themeManager.setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: l10n.settingsTitle,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
          if (isDesktop) ...[
            const SizedBox(width: 6),
            OutlinedButton(onPressed: _goLogin, child: Text(l10n.loginBtn)),
            const SizedBox(width: 8),
            FilledButton(onPressed: _goRegister, child: Text(l10n.registerBtn)),
            const SizedBox(width: 16),
          ],
        ],
      ),
      drawer: isDesktop
          ? null
          : Drawer(
              child: SafeArea(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          const BrandLogoMark(size: 40),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              l10n.appTitle,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(),
                    ListTile(leading: const Icon(Icons.home_outlined), title: const Text('Home'), onTap: () { Navigator.pop(context); _scrollTo(_homeKey); }),
                    ListTile(leading: const Icon(Icons.info_outline), title: const Text('About'), onTap: () { Navigator.pop(context); _scrollTo(_aboutKey); }),
                    ListTile(leading: const Icon(Icons.route_outlined), title: const Text('How It Works'), onTap: () { Navigator.pop(context); _scrollTo(_howItWorksKey); }),
                    ListTile(leading: const Icon(Icons.grid_view_outlined), title: const Text('Services'), onTap: () { Navigator.pop(context); _scrollTo(_servicesKey); }),
                    ListTile(leading: const Icon(Icons.mail_outline), title: const Text('Contact'), onTap: () { Navigator.pop(context); _scrollTo(_contactKey); }),
                    const Divider(),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      child: FilledButton.icon(onPressed: () { Navigator.pop(context); _goRegister(); }, icon: const Icon(Icons.person_add), label: Text(l10n.registerBtn)),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: OutlinedButton.icon(onPressed: () { Navigator.pop(context); _goLogin(); }, icon: const Icon(Icons.login), label: Text(l10n.loginBtn)),
                    ),
                  ],
                ),
              ),
            ),
      body: SingleChildScrollView(
        controller: _scrollController,
        child: Column(
          children: [
            HeroSection(
              key: _homeKey,
              apiConnected: _apiConnected,
              onGetStarted: _goRegister,
              onLogin: _goLogin,
              onLearnMore: () => _scrollTo(_howItWorksKey),
            ),
            AboutSection(key: _aboutKey),
            HowItWorksSection(key: _howItWorksKey),
            FeaturesSection(key: _servicesKey),
            ContactSection(key: _contactKey),
          ],
        ),
      ),
    );
  }
}
