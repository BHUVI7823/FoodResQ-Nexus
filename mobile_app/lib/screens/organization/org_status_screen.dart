import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/organization_provider.dart';
import '../../widgets/accessible_widgets.dart';
import '../../widgets/modern_ui.dart';
import 'org_documents_screen.dart';
import 'org_profile_screen.dart';

class OrgStatusScreen extends StatelessWidget {
  const OrgStatusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final org = context.watch<OrganizationProvider>().organization;
    final status = (org?['verification_status'] as String?) ?? 'not_submitted';

    IconData icon;
    Color color;
    String label;

    final scheme = Theme.of(context).colorScheme;
    switch (status) {
      case 'approved':
        icon = Icons.verified;
        color = const Color(0xFF10B981);
        label = l10n.statusApproved;
        break;
      case 'pending':
        icon = Icons.hourglass_top;
        color = scheme.tertiary;
        label = l10n.statusPending;
        break;
      case 'rejected':
        icon = Icons.cancel;
        color = scheme.error;
        label = l10n.statusRejected;
        break;
      default:
        icon = Icons.info_outline;
        color = scheme.onSurfaceVariant;
        label = l10n.statusNotSubmitted;
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.orgStatusTitle)),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InfoGuidanceBanner(
                      message: '${l10n.orgStatusTitle}: $label',
                    ),
                    const SizedBox(height: 24),
                    StatusBadge(status: status),
                    const SizedBox(height: 16),
                    Icon(icon, size: 84, color: color),
                    const SizedBox(height: 14),
                    Text(
                      label,
                      style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: color),
                    ),
                    if (status == 'rejected' && org?['rejection_reason'] != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        '${l10n.rejectReasonLabel}: ${org!['rejection_reason']}',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, color: scheme.error),
                      ),
                    ],
                    const SizedBox(height: 28),
                    if (status == 'rejected' || status == 'not_submitted') ...[
                      AccessibleActionButton(
                        label: l10n.editBtn,
                        icon: Icons.edit,
                        onPressed: org == null
                            ? null
                            : () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => OrgProfileScreen(existingOrg: org)),
                                ),
                      ),
                      const SizedBox(height: 12),
                      AccessibleActionButton(
                        label: l10n.uploadDocBtn,
                        icon: Icons.upload_file,
                        backgroundColor: scheme.secondary,
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const OrgDocumentsScreen()),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
