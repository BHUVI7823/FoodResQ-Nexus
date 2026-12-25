import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/admin_provider.dart';
import '../../widgets/accessible_widgets.dart';

class AdminHistoryScreen extends StatefulWidget {
  const AdminHistoryScreen({super.key});

  @override
  State<AdminHistoryScreen> createState() => _AdminHistoryScreenState();
}

class _AdminHistoryScreenState extends State<AdminHistoryScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        context.read<AdminProvider>().fetchVerificationHistory();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final admin = context.watch<AdminProvider>();

    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.verificationHistoryTitle)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            InfoGuidanceBanner(message: l10n.verificationHistoryTitle),
            const SizedBox(height: 12),
            Expanded(
              child: admin.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      itemCount: admin.history.length,
                      itemBuilder: (_, i) {
                        final log = admin.history[i] as Map<String, dynamic>;
                        final isApproved = log['action'] == 'organization_approved';
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: Icon(
                              isApproved ? Icons.verified : Icons.cancel,
                              color: isApproved ? const Color(0xFF10B981) : scheme.error,
                              size: 28,
                            ),
                            title: Text(log['details'] ?? log['action'] ?? ''),
                            subtitle: Text('Admin #${log['user_id']} • ${log['created_at']}'),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
