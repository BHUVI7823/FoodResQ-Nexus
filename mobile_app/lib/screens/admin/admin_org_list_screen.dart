import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/admin_provider.dart';
import '../../widgets/accessible_widgets.dart';
import '../../widgets/modern_ui.dart';
import 'admin_org_review_screen.dart';

class AdminOrgListScreen extends StatefulWidget {
  const AdminOrgListScreen({super.key});

  @override
  State<AdminOrgListScreen> createState() => _AdminOrgListScreenState();
}

class _AdminOrgListScreenState extends State<AdminOrgListScreen> {
  String _selectedStatus = '';
  String _selectedType = '';

  static const _statuses = ['', 'pending', 'approved', 'rejected', 'not_submitted'];
  static const _types = [
    '',
    'restaurant',
    'hotel',
    'supermarket',
    'grocery',
    'homeless_shelter',
    'ngo',
    'orphanage',
    'old_age_home',
    'community_kitchen',
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        context.read<AdminProvider>().fetchOrganizations();
      }
    });
  }

  void _applyFilters() {
    context.read<AdminProvider>().fetchOrganizations(
          status: _selectedStatus.isEmpty ? null : _selectedStatus,
          orgType: _selectedType.isEmpty ? null : _selectedType,
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final admin = context.watch<AdminProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.verificationListTitle)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            InfoGuidanceBanner(message: l10n.verificationListTitle),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedStatus,
                    decoration: InputDecoration(
                      labelText: l10n.filterStatusLabel,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: _statuses
                        .map((s) => DropdownMenuItem(
                              value: s,
                              child: Text(s.isEmpty ? l10n.allFilter : s.toUpperCase()),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _selectedStatus = v);
                        _applyFilters();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedType,
                    decoration: InputDecoration(
                      labelText: l10n.filterTypeLabel,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: _types
                        .map((t) => DropdownMenuItem(
                              value: t,
                              child: Text(t.isEmpty ? l10n.allFilter : t.replaceAll('_', ' ').toUpperCase()),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _selectedType = v);
                        _applyFilters();
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: admin.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : admin.organizations.isEmpty
                      ? const Center(
                          child: EmptyStateCard(
                            icon: Icons.business_outlined,
                            title: 'No Organizations Found',
                            message: 'Try adjusting your status or type filter.',
                          ),
                        )
                      : ListView.builder(
                          itemCount: admin.organizations.length,
                          itemBuilder: (_, i) {
                            final org = admin.organizations[i] as Map<String, dynamic>;
                            final status = (org['verification_status'] ?? '').toString();
                            final scheme = Theme.of(context).colorScheme;
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                leading: Icon(
                                  status == 'approved'
                                      ? Icons.verified
                                      : status == 'rejected'
                                          ? Icons.cancel
                                          : Icons.hourglass_top,
                                  size: 30,
                                  color: status == 'approved'
                                      ? const Color(0xFF10B981)
                                      : status == 'rejected'
                                          ? scheme.error
                                          : scheme.tertiary,
                                ),
                                title: Text(
                                  org['name'] ?? '',
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                                subtitle: Text('${org['org_type']}'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    StatusBadge(status: status),
                                    const SizedBox(width: 6),
                                    const Icon(Icons.chevron_right),
                                  ],
                                ),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => AdminOrgReviewScreen(orgId: org['id'] as int),
                                  ),
                                ),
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
