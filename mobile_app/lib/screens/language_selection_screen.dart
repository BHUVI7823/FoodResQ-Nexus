import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/settings_provider.dart';
import '../widgets/accessible_widgets.dart';
import '../widgets/modern_ui.dart';
import 'login_screen.dart';

class LanguageSelectionScreen extends StatelessWidget {
  const LanguageSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const BrandLogoMark(size: 64),
              const SizedBox(height: 16),
              Text(
                l10n.appTitle,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                l10n.chooseLanguage,
                style: const TextStyle(fontSize: 20),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              Expanded(
                child: ListView(
                  children: [
                    _LanguageCard(
                      title: 'English',
                      subtitle: 'Continue in English',
                      selected: settings.locale.languageCode == 'en',
                      onTap: () => settings.setLocale('en'),
                    ),
                    const SizedBox(height: 12),
                    _LanguageCard(
                      title: 'தமிழ் (Tamil)',
                      subtitle: 'தமிழில் தொடரவும்',
                      selected: settings.locale.languageCode == 'ta',
                      onTap: () => settings.setLocale('ta'),
                    ),
                    const SizedBox(height: 12),
                    _LanguageCard(
                      title: 'తెలుగు (Telugu)',
                      subtitle: 'తెలుగులో కొనసాగించండి',
                      selected: settings.locale.languageCode == 'te',
                      onTap: () => settings.setLocale('te'),
                    ),
                    const SizedBox(height: 12),
                    _LanguageCard(
                      title: 'ಕನ್ನಡ (Kannada)',
                      subtitle: 'ಕನ್ನಡದಲ್ಲಿ ಮುಂದುವರಿಸಿ',
                      selected: settings.locale.languageCode == 'kn',
                      onTap: () => settings.setLocale('kn'),
                    ),
                    const SizedBox(height: 12),
                    _LanguageCard(
                      title: 'മലയാളം (Malayalam)',
                      subtitle: 'മലയാളത്തിൽ തുടരുക',
                      selected: settings.locale.languageCode == 'ml',
                      onTap: () => settings.setLocale('ml'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AccessibleActionButton(
                label: l10n.continueBtn,
                icon: Icons.arrow_forward,
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _LanguageCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary.withValues(alpha: 0.16)
                : scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? scheme.primary : Theme.of(context).dividerColor,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.check_circle : Icons.language,
                size: 34,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                  Text(subtitle, style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
