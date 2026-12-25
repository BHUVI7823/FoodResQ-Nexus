import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/admin_provider.dart';
import '../../widgets/modern_ui.dart';
import 'admin_user_detail_screen.dart';

class AdminUserManagementScreen extends StatefulWidget {
  const AdminUserManagementScreen({super.key});

  @override
  State<AdminUserManagementScreen> createState() => _AdminUserManagementScreenState();
}

class _AdminUserManagementScreenState extends State<AdminUserManagementScreen> {
  final _searchCtrl = TextEditingController();
  String _roleFilter = '';
  String _statusFilter = '';
  bool _flaggedOnly = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final admin = context.read<AdminProvider>();
      await Future.wait([
        admin.fetchUserSummary(),
        admin.fetchUsers(
          search: _searchCtrl.text,
          role: _roleFilter.isEmpty ? null : _roleFilter,
          accountStatus: _statusFilter.isEmpty ? null : _statusFilter,
          isFlagged: _flaggedOnly ? true : null,
        ),
      ]);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    final summary = admin.userSummary ?? {};
    final users = admin.users;
    final isWide = MediaQuery.of(context).size.width >= 900;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('User Management'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GridView.count(
              crossAxisCount: isWide ? 6 : 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: isWide ? 1.25 : 1.45,
              children: [
                StatTile(label: 'Total Users', value: '${summary['total_users'] ?? users.length}', icon: Icons.people_outline),
                StatTile(label: 'Active', value: '${summary['active_users'] ?? 0}', icon: Icons.check_circle_outline, accentColor: const Color(0xFF16865C)),
                StatTile(label: 'Suspended', value: '${summary['suspended_users'] ?? 0}', icon: Icons.block, accentColor: scheme.error),
                StatTile(label: 'Unverified', value: '${summary['pending_verification_users'] ?? 0}', icon: Icons.hourglass_top, accentColor: const Color(0xFFE9A23B)),
                StatTile(label: 'Verified Orgs', value: '${summary['verified_organizations'] ?? 0}', icon: Icons.verified_outlined, accentColor: scheme.primary),
                StatTile(label: 'Flagged', value: '${summary['flagged_users'] ?? 0}', icon: Icons.flag_outlined, accentColor: const Color(0xFFE9A23B)),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: isWide ? 280 : double.infinity,
                      child: TextField(
                        controller: _searchCtrl,
                        decoration: InputDecoration(
                          labelText: 'Search name, email or phone',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.arrow_forward),
                            onPressed: _load,
                          ),
                        ),
                        onSubmitted: (_) => _load(),
                      ),
                    ),
                    SizedBox(
                      width: isWide ? 180 : 165,
                      child: DropdownButtonFormField<String>(
                        initialValue: _roleFilter,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Role'),
                        items: const [
                          DropdownMenuItem(value: '', child: Text('All Roles')),
                          DropdownMenuItem(value: 'donor', child: Text('Donor')),
                          DropdownMenuItem(value: 'recipient', child: Text('Recipient')),
                          DropdownMenuItem(value: 'volunteer', child: Text('Volunteer')),
                          DropdownMenuItem(value: 'admin', child: Text('Admin')),
                        ],
                        onChanged: (v) {
                          setState(() => _roleFilter = v ?? '');
                          _load();
                        },
                      ),
                    ),
                    SizedBox(
                      width: isWide ? 180 : 165,
                      child: DropdownButtonFormField<String>(
                        initialValue: _statusFilter,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: const [
                          DropdownMenuItem(value: '', child: Text('All Statuses')),
                          DropdownMenuItem(value: 'active', child: Text('Active')),
                          DropdownMenuItem(value: 'suspended', child: Text('Suspended')),
                          DropdownMenuItem(value: 'deleted', child: Text('Deleted')),
                        ],
                        onChanged: (v) {
                          setState(() => _statusFilter = v ?? '');
                          _load();
                        },
                      ),
                    ),
                    FilterChip(
                      label: const Text('Flagged Only'),
                      selected: _flaggedOnly,
                      onSelected: (v) {
                        setState(() => _flaggedOnly = v);
                        _load();
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const LinearProgressIndicator(minHeight: 3)
            else if (users.isEmpty)
              const EmptyStateCard(
                icon: Icons.people_outline,
                title: 'No Matching Users',
                message: 'Adjust your search or filters to view accounts.',
              )
            else if (isWide)
              Card(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('ID')),
                      DataColumn(label: Text('Name')),
                      DataColumn(label: Text('Email')),
                      DataColumn(label: Text('Roles')),
                      DataColumn(label: Text('Verified')),
                      DataColumn(label: Text('Status')),
                      DataColumn(label: Text('Action')),
                    ],
                    rows: [
                      for (final raw in users)
                        DataRow(
                          cells: [
                            DataCell(Text('${(raw as Map)['id']}')),
                            DataCell(Row(
                              children: [
                                Text(raw['full_name']?.toString() ?? ''),
                                if (raw['is_flagged'] == true) ...[
                                  const SizedBox(width: 6),
                                  const Icon(Icons.flag, size: 16, color: Color(0xFFE9A23B)),
                                ],
                              ],
                            )),
                            DataCell(Text(raw['email']?.toString() ?? '')),
                            DataCell(Text(((raw['roles'] as List?) ?? [raw['role']]).join(', '))),
                            DataCell(Text(raw['is_verified'] == true ? 'Verified' : 'Pending')),
                            DataCell(StatusBadge(status: (raw['account_status'] ?? 'active').toString())),
                            DataCell(
                              TextButton(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => AdminUserDetailScreen(userId: (raw['id'] as num).toInt()),
                                  ),
                                ).then((_) => _load()),
                                child: const Text('Manage'),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              )
            else
              for (final raw in users)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFFE5F5ED),
                      child: Icon(
                        (raw as Map)['is_flagged'] == true ? Icons.flag : Icons.person,
                        color: raw['is_flagged'] == true ? const Color(0xFFE9A23B) : scheme.primary,
                      ),
                    ),
                    title: Text(raw['full_name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${raw['email']}\nRoles: ${((raw['roles'] as List?) ?? [raw['role']]).join(', ')}'),
                    isThreeLine: true,
                    trailing: StatusBadge(status: (raw['account_status'] ?? 'active').toString()),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AdminUserDetailScreen(userId: (raw['id'] as num).toInt()),
                      ),
                    ).then((_) => _load()),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
