import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/admin_provider.dart';
import '../../widgets/modern_ui.dart';

class AdminUserDetailScreen extends StatefulWidget {
  final int userId;
  const AdminUserDetailScreen({super.key, required this.userId});

  @override
  State<AdminUserDetailScreen> createState() => _AdminUserDetailScreenState();
}

class _AdminUserDetailScreenState extends State<AdminUserDetailScreen> {
  Map<String, dynamic>? _user;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await context.read<AdminProvider>().fetchUserDetail(widget.userId);
      if (mounted) setState(() => _user = data);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Theme.of(context).colorScheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<String?> _promptReason(String title, String hint, {String confirmLabel = 'Confirm', bool destructive = false}) {
    return showDialog<String>(
      context: context,
      builder: (_) => _ReasonDialog(
        title: title,
        hint: hint,
        confirmLabel: confirmLabel,
        destructive: destructive,
      ),
    );
  }

  Future<void> _handleFlag() async {
    final reason = await _promptReason(
      'Flag Suspicious Account',
      'Reason for flagging this account for investigation',
      confirmLabel: 'Flag Account',
    );
    if (reason == null || !mounted) return;
    try {
      await context.read<AdminProvider>().flagUser(widget.userId, reason);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Account flagged for investigation.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Theme.of(context).colorScheme.error),
        );
      }
    }
  }

  Future<void> _handleSuspend() async {
    final reason = await _promptReason(
      'Suspend Account',
      'This blocks login and revokes all active sessions. Enter reason:',
      confirmLabel: 'Suspend Account',
      destructive: true,
    );
    if (reason == null || !mounted) return;
    try {
      await context.read<AdminProvider>().suspendUser(widget.userId, reason);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Account suspended and sessions revoked.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Theme.of(context).colorScheme.error),
        );
      }
    }
  }

  Future<void> _handleRestore() async {
    final reason = await _promptReason(
      'Restore Account',
      'Enter reason for restoring this suspended account:',
      confirmLabel: 'Restore Account',
    );
    if (reason == null || !mounted) return;
    try {
      await context.read<AdminProvider>().restoreUser(widget.userId, reason);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Account restored.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Theme.of(context).colorScheme.error),
        );
      }
    }
  }

  Future<void> _handlePermanentDelete() async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _DeleteWithTotpDialog(),
    );
    if (result == null || !mounted) return;
    try {
      await context.read<AdminProvider>().deleteUserPermanently(
            widget.userId,
            reason: result.$1,
            totpCode: result.$2,
          );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Account anonymized & permanently disabled. Historical records preserved.')),
        );
      }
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
    final scheme = Theme.of(context).colorScheme;
    final u = _user;

    return Scaffold(
      appBar: AppBar(title: Text('User #${widget.userId}')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : u == null
              ? const Center(child: Text('User not found'))
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 780),
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        u['full_name']?.toString() ?? 'User',
                                        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                    StatusBadge(status: (u['account_status'] ?? 'active').toString()),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text('User ID: ${u['id']}'),
                                Text('Email: ${u['email']}'),
                                Text('Phone: ${u['phone']}'),
                                Text('Roles: ${((u['roles'] as List?) ?? []).join(', ')}'),
                                Text('Verified: ${u['is_verified'] == true ? 'Yes' : 'No'}'),
                                Text('Created: ${u['created_at']}'),
                                if (u['is_flagged'] == true) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    'Flagged: ${u['flag_reason'] ?? ''}',
                                    style: TextStyle(color: scheme.tertiary, fontWeight: FontWeight.w700),
                                  ),
                                ],
                                if (u['suspended_reason'] != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Suspended Reason: ${u['suspended_reason']}',
                                    style: TextStyle(color: scheme.error, fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (u['organization'] != null)
                          Card(
                            child: ListTile(
                              leading: Icon(Icons.business, color: scheme.primary),
                              title: Text((u['organization'] as Map)['name']?.toString() ?? ''),
                              subtitle: Text((u['organization'] as Map)['org_type']?.toString() ?? ''),
                              trailing: StatusBadge(
                                status: (u['organization'] as Map)['verification_status']?.toString() ?? 'pending',
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: StatTile(
                                label: 'Donations',
                                value: '${(u['activity_counts'] as Map?)?['donations'] ?? 0}',
                                icon: Icons.volunteer_activism_outlined,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: StatTile(
                                label: 'Requests',
                                value: '${(u['activity_counts'] as Map?)?['requests'] ?? 0}',
                                icon: Icons.assignment_outlined,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: StatTile(
                                label: 'Deliveries',
                                value: '${(u['activity_counts'] as Map?)?['deliveries'] ?? 0}',
                                icon: Icons.local_shipping_outlined,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Investigation Indicators',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 8),
                                if (((u['suspicious_indicators'] as List?) ?? []).isEmpty)
                                  Text(
                                    'No automated suspicious activity indicators detected.',
                                    style: TextStyle(color: scheme.onSurfaceVariant),
                                  )
                                else
                                  for (final ind in (u['suspicious_indicators'] as List))
                                    Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 3),
                                      child: Row(
                                        children: [
                                          Icon(Icons.warning_amber_rounded, size: 18, color: scheme.tertiary),
                                          const SizedBox(width: 8),
                                          Expanded(child: Text(ind.toString())),
                                        ],
                                      ),
                                    ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (u['account_status'] != 'deleted')
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _handleFlag,
                                icon: const Icon(Icons.flag_outlined),
                                label: const Text('Flag Account'),
                              ),
                              if (u['account_status'] == 'active')
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE9A23B), foregroundColor: Colors.black87),
                                  onPressed: _handleSuspend,
                                  icon: const Icon(Icons.block),
                                  label: const Text('Suspend Account'),
                                ),
                              if (u['account_status'] == 'suspended')
                                FilledButton.icon(
                                  onPressed: _handleRestore,
                                  icon: const Icon(Icons.restore),
                                  label: const Text('Restore Account'),
                                ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(foregroundColor: scheme.error),
                                onPressed: _handlePermanentDelete,
                                icon: Icon(Icons.delete_forever, color: scheme.error),
                                label: const Text('Permanent Delete'),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
    );
  }
}

class _ReasonDialog extends StatefulWidget {
  final String title;
  final String hint;
  final String confirmLabel;
  final bool destructive;

  const _ReasonDialog({
    required this.title,
    required this.hint,
    required this.confirmLabel,
    required this.destructive,
  });

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _ctrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _ctrl,
          maxLines: 3,
          decoration: InputDecoration(labelText: 'Reason', hintText: widget.hint),
          validator: (v) => (v == null || v.trim().length < 5) ? 'Enter at least 5 characters' : null,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          style: widget.destructive ? FilledButton.styleFrom(backgroundColor: scheme.error) : null,
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              Navigator.pop(context, _ctrl.text.trim());
            }
          },
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

class _DeleteWithTotpDialog extends StatefulWidget {
  const _DeleteWithTotpDialog();

  @override
  State<_DeleteWithTotpDialog> createState() => _DeleteWithTotpDialogState();
}

class _DeleteWithTotpDialogState extends State<_DeleteWithTotpDialog> {
  final _reasonCtrl = TextEditingController();
  final _totpCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _confirmed = false;

  @override
  void dispose() {
    _reasonCtrl.dispose();
    _totpCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Permanent Account Deletion'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Warning: Personal information will be anonymized and all sessions revoked. Historical donations, deliveries, and audit logs will be preserved.',
              style: TextStyle(color: scheme.error, fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _reasonCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Deletion Reason'),
              validator: (v) => (v == null || v.trim().length < 5) ? 'Enter at least 5 characters' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _totpCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              decoration: const InputDecoration(labelText: 'Admin 6-digit TOTP Code'),
              validator: (v) => (v == null || v.trim().length != 6) ? 'Enter 6-digit TOTP code' : null,
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _confirmed,
              onChanged: (v) => setState(() => _confirmed = v ?? false),
              title: const Text('I understand this action cannot be undone.', style: TextStyle(fontSize: 13)),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: scheme.error),
          onPressed: !_confirmed
              ? null
              : () {
                  if (_formKey.currentState!.validate()) {
                    Navigator.pop(context, (_reasonCtrl.text.trim(), _totpCtrl.text.trim()));
                  }
                },
          child: const Text('Delete Permanently'),
        ),
      ],
    );
  }
}
