import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/organization_provider.dart';
import '../../widgets/accessible_widgets.dart';
import 'org_documents_screen.dart';
import 'org_profile_screen.dart';
import 'org_status_screen.dart';

class OrgDetailsScreen extends StatefulWidget {
  const OrgDetailsScreen({super.key});

  @override
  State<OrgDetailsScreen> createState() => _OrgDetailsScreenState();
}

class _OrgDetailsScreenState extends State<OrgDetailsScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        context.read<OrganizationProvider>().fetchMyOrganization();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final orgProvider = context.watch<OrganizationProvider>();
    final org = orgProvider.organization;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.orgDetailsTitle)),
      body: orgProvider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : org == null
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.business_center,
                        size: 72,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: 16),
                      InfoGuidanceBanner(
                        message: l10n.orgProfileTitle,
                      ),
                      const SizedBox(height: 24),
                      AccessibleActionButton(
                        label: l10n.orgProfileTitle,
                        icon: Icons.add_business,
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const OrgProfileScreen()),
                        ),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Card(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              org['name'] ?? '',
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            Text('${l10n.orgTypeLabel}: ${org['org_type']}'),
                            Text('${l10n.contactPersonLabel}: ${org['contact_person']}'),
                            Text('${l10n.emailLabel}: ${org['email']}'),
                            Text('${l10n.phoneLabel}: ${org['phone']}'),
                            Text('${l10n.addressLabel}: ${org['address']}, ${org['district']}, ${org['state']} - ${org['pin_code']}'),
                            if (org['registration_number'] != null)
                              Text('${l10n.regNumberLabel}: ${org['registration_number']}'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    AccessibleActionButton(
                      label: l10n.editBtn,
                      icon: Icons.edit,
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => OrgProfileScreen(existingOrg: org)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AccessibleActionButton(
                      label: l10n.orgDocsTitle,
                      icon: Icons.upload_file,
                      backgroundColor: Colors.blue.shade700,
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const OrgDocumentsScreen()),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AccessibleActionButton(
                      label: l10n.orgStatusTitle,
                      icon: Icons.verified,
                      backgroundColor: Colors.teal.shade700,
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const OrgStatusScreen()),
                      ),
                    ),
                  ],
                ),
    );
  }
}
