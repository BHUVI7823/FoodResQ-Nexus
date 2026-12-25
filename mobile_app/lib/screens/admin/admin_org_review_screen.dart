import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/admin_provider.dart';
import '../../widgets/accessible_widgets.dart';
import '../../widgets/modern_ui.dart';
import 'admin_doc_preview_screen.dart';

class AdminOrgReviewScreen extends StatefulWidget {
  final int orgId;
  const AdminOrgReviewScreen({super.key, required this.orgId});

  @override
  State<AdminOrgReviewScreen> createState() => _AdminOrgReviewScreenState();
}

class _AdminOrgReviewScreenState extends State<AdminOrgReviewScreen> {
  Map<String, dynamic>? _org;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await context.read<AdminProvider>().fetchOrganizationDetails(widget.orgId);
      if (mounted) setState(() => _org = data);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirmApprove() async {
    final l10n = AppLocalizations.of(context)!;
    final admin = context.read<AdminProvider>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.approveBtn),
        content: Text(l10n.confirmApproveMsg),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancelBtn),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.confirmBtn),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await admin.approveOrganization(widget.orgId);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Theme.of(context).colorScheme.error),
        );
      }
    }
  }

  Future<void> _confirmReject() async {
    final l10n = AppLocalizations.of(context)!;
    final admin = context.read<AdminProvider>();
    final reasonCtrl = TextEditingController();
    String? errorMsg;

    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(l10n.rejectBtn),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: l10n.rejectReasonLabel,
                  errorText: errorMsg,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.cancelBtn),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final text = reasonCtrl.text.trim();
                if (text.length < 5) {
                  setDialogState(() => errorMsg = l10n.rejectReasonRequired);
                  return;
                }
                Navigator.pop(ctx, text);
              },
              child: Text(l10n.confirmBtn),
            ),
          ],
        ),
      ),
    );
    if (reason == null) return;

    try {
      await admin.rejectOrganization(widget.orgId, reason);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Theme.of(context).colorScheme.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final org = _org;
    final docs = (org?['documents'] as List<dynamic>?) ?? [];
    final isPending = org?['verification_status'] == 'pending';

    return Scaffold(
      appBar: AppBar(title: Text(l10n.reviewOrgTitle)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : org == null
              ? Center(child: Text(l10n.errorGeneric))
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    InfoGuidanceBanner(
                      message: '${org['name']} — ${org['verification_status']}',
                    ),
                    const SizedBox(height: 14),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              org['name'] ?? '',
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            Text('${l10n.orgTypeLabel}: ${org['org_type']}'),
                            Text('${l10n.contactPersonLabel}: ${org['contact_person']}'),
                            Text('${l10n.emailLabel}: ${org['email']}'),
                            Text('${l10n.phoneLabel}: ${org['phone']}'),
                            Text('${l10n.addressLabel}: ${org['address']}, ${org['district']}, ${org['state']} - ${org['pin_code']}'),
                            if (org['registration_number'] != null)
                              Text('${l10n.regNumberLabel}: ${org['registration_number']}'),
                            if (org['rejection_reason'] != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  '${l10n.rejectReasonLabel}: ${org['rejection_reason']}',
                                  style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.bold),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.orgDocsTitle,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    ...docs.map((raw) {
                      final d = raw as Map<String, dynamic>;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: Icon(Icons.description, color: Theme.of(context).colorScheme.primary),
                          title: Text(d['document_type'] ?? ''),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: StatusBadge(status: (d['status'] ?? 'pending').toString()),
                            ),
                          ),
                          trailing: const Icon(Icons.visibility),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AdminDocPreviewScreen(
                                orgId: widget.orgId,
                                docId: d['id'] as int,
                                docType: d['document_type'] ?? '',
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                    if (isPending) ...[
                      const SizedBox(height: 20),
                      AccessibleActionButton(
                        label: l10n.approveBtn,
                        icon: Icons.check_circle,
                        backgroundColor: const Color(0xFF10B981),
                        onPressed: _confirmApprove,
                      ),
                      const SizedBox(height: 12),
                      AccessibleActionButton(
                        label: l10n.rejectBtn,
                        icon: Icons.cancel,
                        backgroundColor: Theme.of(context).colorScheme.error,
                        onPressed: _confirmReject,
                      ),
                    ],
                  ],
                ),
    );
  }
}
