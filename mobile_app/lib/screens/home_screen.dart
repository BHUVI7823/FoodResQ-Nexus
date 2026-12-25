import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../widgets/accessible_widgets.dart';
import 'login_screen.dart';
import 'organization/org_details_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final role = auth.activeRole ?? 'donor';
    final canManageOrg = role == 'donor' || role == 'recipient';

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: l10n.settingsTitle,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${l10n.welcomeUser}, ${user?['full_name'] ?? ''}',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text('Role: ${role.toUpperCase()}'),
                    if (user?['email'] != null) Text('${user!['email']}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (canManageOrg) ...[
              AccessibleActionButton(
                label: l10n.orgDetailsTitle,
                icon: Icons.business,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const OrgDetailsScreen()),
                ),
              ),
              const SizedBox(height: 12),
            ],
            const Spacer(),
            AccessibleActionButton(
              label: l10n.logoutBtn,
              icon: Icons.logout,
              backgroundColor: Theme.of(context).colorScheme.error,
              onPressed: () async {
                await auth.logout();
                if (context.mounted) {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                    (_) => false,
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
