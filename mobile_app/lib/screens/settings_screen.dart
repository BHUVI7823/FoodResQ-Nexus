import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme_manager.dart';
import '../l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/role_switcher_action.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    final themeManager = context.watch<ThemeManager>();
    final auth = context.watch<AuthProvider>();
    final scheme = Theme.of(context).colorScheme;
    final canAddRole = auth.isAuthenticated &&
        auth.activeRole != 'admin' &&
        auth.authorizedRoles.length < 3;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.language,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: settings.locale.languageCode,
                        decoration: const InputDecoration(prefixIcon: Icon(Icons.language)),
                        items: const [
                          DropdownMenuItem(value: 'en', child: Text('English')),
                          DropdownMenuItem(value: 'ta', child: Text('தமிழ் (Tamil)')),
                          DropdownMenuItem(value: 'te', child: Text('తెలుగు (Telugu)')),
                          DropdownMenuItem(value: 'kn', child: Text('ಕನ್ನಡ (Kannada)')),
                          DropdownMenuItem(value: 'ml', child: Text('മലയാളം (Malayalam)')),
                        ],
                        onChanged: (val) {
                          if (val != null) settings.setLocale(val);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Appearance',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined), label: Text('Light')),
                          ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined), label: Text('Dark')),
                          ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_outlined), label: Text('System')),
                        ],
                        selected: {themeManager.themeMode},
                        onSelectionChanged: (val) => themeManager.setThemeMode(val.first),
                      ),
                      const SizedBox(height: 16),
                      const Text('Accent Color', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final preset in AppThemePreset.values)
                            ChoiceChip(
                              avatar: CircleAvatar(
                                backgroundColor: preset == AppThemePreset.custom
                                    ? themeManager.customColor
                                    : ThemeManager.presetColors[preset],
                                radius: 9,
                              ),
                              label: Text(ThemeManager.labelForPreset(preset)),
                              selected: themeManager.preset == preset,
                              onSelected: (_) => themeManager.setPreset(preset),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: themeManager.highContrast,
                        onChanged: (val) => themeManager.setHighContrast(val),
                        secondary: const Icon(Icons.contrast),
                        title: const Text('High Contrast Mode', style: TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: const Text('Stronger borders and text contrast'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.textSize,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<double>(
                        segments: const [
                          ButtonSegment(value: 1.0, label: Text('A  Normal')),
                          ButtonSegment(value: 1.2, label: Text('A+ Large')),
                          ButtonSegment(value: 1.4, label: Text('A++ Extra')),
                        ],
                        selected: {settings.textScale},
                        onSelectionChanged: (val) => settings.setTextScale(val.first),
                      ),
                    ],
                  ),
                ),
              ),
              if (auth.isAuthenticated) ...[
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Account Roles',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final r in auth.authorizedRoles)
                              Chip(
                                avatar: Icon(Icons.verified_user, size: 16, color: scheme.primary),
                                label: Text(r[0].toUpperCase() + r.substring(1)),
                              ),
                          ],
                        ),
                        if (canAddRole) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: auth.isLoading ? null : () => showAddAnotherRoleDialog(context),
                            icon: const Icon(Icons.add_circle_outline),
                            label: const Text('Add Another Role'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
