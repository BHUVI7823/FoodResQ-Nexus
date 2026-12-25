import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../screens/role_dashboard_router.dart';

Future<String?> _promptAdminTotpDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (_) => const _AdminTotpDialog(),
  );
}

class _AdminTotpDialog extends StatefulWidget {
  const _AdminTotpDialog();

  @override
  State<_AdminTotpDialog> createState() => _AdminTotpDialogState();
}

class _AdminTotpDialogState extends State<_AdminTotpDialog> {
  final _ctrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Admin 2FA Verification'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Enter the 6-digit TOTP code from your authenticator app to switch to Admin:',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _ctrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: const InputDecoration(
                labelText: '6-digit TOTP Code',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().length != 6) ? 'Enter 6-digit code' : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              Navigator.pop(context, _ctrl.text.trim());
            }
          },
          child: const Text('Verify & Switch'),
        ),
      ],
    );
  }
}

Future<void> showAddAnotherRoleDialog(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  const allSelfService = ['donor', 'recipient', 'volunteer'];
  final available = allSelfService
      .where((r) => !auth.authorizedRoles.contains(r))
      .toList();

  if (available.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('All available roles are already added.')),
    );
    return;
  }

  String labelFor(String r) =>
      r[0].toUpperCase() + r.substring(1);

  final selected = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Add Another Role'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Select a role to add to your existing verified account:'),
          const SizedBox(height: 12),
          for (final role in available)
            ListTile(
              leading: Icon(
                role == 'donor'
                    ? Icons.storefront
                    : role == 'recipient'
                        ? Icons.home_work
                        : Icons.delivery_dining,
              ),
              title: Text(labelFor(role)),
              onTap: () => Navigator.pop(ctx, role),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
      ],
    ),
  );

  if (selected == null || !context.mounted) return;
  try {
    await auth.addRole(selected);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${labelFor(selected)} role added. You can now switch to it.'),
          backgroundColor: Colors.green.shade700,
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }
}

class RoleSwitcherAction extends StatelessWidget {
  const RoleSwitcherAction({super.key});

  static const _selfServiceRoles = ['donor', 'recipient', 'volunteer'];

  String _labelForRole(String role) {
    switch (role) {
      case 'donor':
        return 'Donor';
      case 'recipient':
        return 'Recipient';
      case 'volunteer':
        return 'Volunteer';
      case 'admin':
        return 'Admin';
      default:
        return role;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final active = auth.activeRole;
    final authorized = auth.authorizedRoles;

    if (active == null) return const SizedBox.shrink();

    final hasMoreToAdd = active != 'admin' &&
        _selfServiceRoles.any((r) => !authorized.contains(r));

    return PopupMenuButton<String>(
      tooltip: 'Switch Role',
      icon: const Icon(Icons.swap_horiz),
      onSelected: (value) async {
        if (value == '__add_role__') {
          await showAddAnotherRoleDialog(context);
          return;
        }

        if (value == active) return;
        String? totpCode;
        if (value == 'admin') {
          totpCode = await _promptAdminTotpDialog(context);
          if (totpCode == null || !context.mounted) return;
        }
        try {
          await auth.switchRole(value, totpCode: totpCode);
          if (context.mounted) {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(
                builder: (_) => RoleDashboardRouter.screenForRole(value),
              ),
              (_) => false,
            );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(e.toString()),
                backgroundColor: Colors.red.shade700,
              ),
            );
          }
        }
      },
      itemBuilder: (_) => [
        for (final r in authorized)
          PopupMenuItem<String>(
            value: r,
            child: Row(
              children: [
                Icon(
                  r == active ? Icons.check_circle : Icons.circle_outlined,
                  size: 18,
                  color: r == active ? Colors.green.shade700 : Colors.grey,
                ),
                const SizedBox(width: 8),
                Text('Switch to ${_labelForRole(r)}'),
              ],
            ),
          ),
        if (hasMoreToAdd) const PopupMenuDivider(),
        if (hasMoreToAdd)
          const PopupMenuItem<String>(
            value: '__add_role__',
            child: Row(
              children: [
                Icon(Icons.add_circle_outline, size: 18),
                SizedBox(width: 8),
                Text('Add Another Role'),
              ],
            ),
          ),
      ],
    );
  }
}
