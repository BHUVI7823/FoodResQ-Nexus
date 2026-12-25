import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/accessible_widgets.dart';
import '../../widgets/modern_ui.dart';
import '../../widgets/saas_dashboard_shell.dart';
import '../settings_screen.dart';
import 'admin_history_screen.dart';
import 'admin_org_list_screen.dart';
import 'admin_user_management_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadAll);
  }

  Future<void> _loadAll() async {
    if (!mounted) return;
    final admin = context.read<AdminProvider>();
    await Future.wait([
      admin.fetchDashboard(),
      admin.fetchUsers(),
      admin.fetchDeliveries(),
    ]);
  }

  void _openUserManagement() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AdminUserManagementScreen()),
    );
  }

  void _openOrgVerification() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AdminOrgListScreen()),
    );
  }

  void _openHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AdminHistoryScreen()),
    );
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final admin = context.watch<AdminProvider>();
    final auth = context.watch<AuthProvider>();
    final dash = admin.dashboard ?? {};
    final stats = admin.analytics ?? {};
    final scheme = Theme.of(context).colorScheme;
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 960;

    final totalDonatedKg = (stats['total_donated_kg'] ?? 0).toDouble();
    final totalRedistributedKg = (stats['total_redistributed_kg'] ?? 0).toDouble();
    final activeDonations = (stats['active_donations'] ?? 0);
    final completedDeliveries = (stats['completed_deliveries'] ?? 0);
    final activeVolunteers = (stats['total_volunteers'] ?? 0);
    final pendingVerifications =
        dash['pending_count'] ?? stats['pending_verifications'] ?? 0;

    final overviewBody = RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          WelcomeBanner(
            greeting: 'Welcome, ${auth.user?['full_name'] ?? 'Administrator'}',
            subtitle:
                'Manage users, verify organizations, and monitor food redistribution.',
            roleLabel: 'Admin',
            roleIcon: Icons.admin_panel_settings,
            actions: [
              FilledButton.icon(
                onPressed: _openUserManagement,
                icon: const Icon(Icons.manage_accounts_outlined),
                label: const Text('User Management'),
              ),
              OutlinedButton.icon(
                onPressed: _openOrgVerification,
                icon: const Icon(Icons.fact_check_outlined),
                label: Text(l10n.verificationListTitle),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (admin.isLoading)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: LinearProgressIndicator(minHeight: 3),
            ),
          const Text(
            'Admin Services',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: isDesktop ? 4 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: isDesktop ? 1.45 : 1.15,
            children: [
              ServiceTile(
                title: 'Platform Overview',
                subtitle: 'Live stats',
                icon: Icons.dashboard_outlined,
                onTap: () => setState(() => _selectedIndex = 0),
              ),
              ServiceTile(
                title: 'User Management',
                subtitle: 'Search, flag, suspend',
                icon: Icons.manage_accounts_outlined,
                badge: '${admin.users.length}',
                onTap: _openUserManagement,
              ),
              ServiceTile(
                title: l10n.verificationListTitle,
                subtitle: 'Review organizations',
                icon: Icons.fact_check_outlined,
                badge: pendingVerifications > 0 ? '$pendingVerifications' : null,
                onTap: _openOrgVerification,
              ),
              ServiceTile(
                title: 'Manage Donations',
                subtitle: '$activeDonations active',
                icon: Icons.inventory_2_outlined,
                onTap: () => setState(() => _selectedIndex = 0),
              ),
              ServiceTile(
                title: 'Manage Deliveries',
                subtitle: '${admin.deliveries.length} pending',
                icon: Icons.local_shipping_outlined,
                onTap: () => setState(() => _selectedIndex = 2),
              ),
              ServiceTile(
                title: 'Analytics',
                subtitle: 'Redistribution data',
                icon: Icons.analytics_outlined,
                onTap: () => setState(() => _selectedIndex = 0),
              ),
              ServiceTile(
                title: 'Audit History',
                subtitle: l10n.verificationHistoryTitle,
                icon: Icons.history,
                onTap: _openHistory,
              ),
              ServiceTile(
                title: 'Settings',
                subtitle: 'Theme & language',
                icon: Icons.settings_outlined,
                onTap: _openSettings,
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'Platform Summary',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: isDesktop ? 3 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: isDesktop ? 1.65 : 1.25,
            children: [
              StatTile(
                label: 'Total Donated',
                value: '${totalDonatedKg.toStringAsFixed(1)} kg',
                icon: Icons.volunteer_activism,
                accentColor: scheme.primary,
              ),
              StatTile(
                label: 'Redistributed',
                value: '${totalRedistributedKg.toStringAsFixed(1)} kg',
                icon: Icons.local_shipping,
                accentColor: scheme.secondary,
              ),
              StatTile(
                label: 'Active Donations',
                value: '$activeDonations',
                icon: Icons.inventory_2,
                accentColor: scheme.primary,
              ),
              StatTile(
                label: 'Delivered Tasks',
                value: '$completedDeliveries',
                icon: Icons.check_circle,
                accentColor: scheme.secondary,
              ),
              StatTile(
                label: l10n.pendingRequests,
                value: '$pendingVerifications',
                icon: Icons.hourglass_top,
                accentColor: scheme.tertiary,
              ),
              StatTile(
                label: 'Volunteers',
                value: '$activeVolunteers',
                icon: Icons.delivery_dining,
                accentColor: scheme.primary,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Flex(
            direction: isDesktop ? Axis.horizontal : Axis.vertical,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: isDesktop ? 6 : 0,
                child: BarChartCard(
                  title: 'Organization Overview',
                  items: [
                    BarChartItem(
                      label: l10n.totalOrgs,
                      value: ((dash['total_organizations'] ?? 0) as num).toDouble(),
                      color: scheme.primary,
                    ),
                    BarChartItem(
                      label: l10n.approvedOrgs,
                      value: ((dash['approved_count'] ?? 0) as num).toDouble(),
                      color: const Color(0xFF16865C),
                    ),
                    BarChartItem(
                      label: l10n.pendingRequests,
                      value: ((dash['pending_count'] ?? 0) as num).toDouble(),
                      color: scheme.tertiary,
                    ),
                    BarChartItem(
                      label: l10n.rejectedOrgs,
                      value: ((dash['rejected_count'] ?? 0) as num).toDouble(),
                      color: scheme.error,
                    ),
                  ],
                ),
              ),
              if (isDesktop) const SizedBox(width: 14) else const SizedBox(height: 14),
              Expanded(
                flex: isDesktop ? 5 : 0,
                child: DonutRingChartCard(
                  title: 'Verification Distribution',
                  centerLabel: 'Organizations',
                  segments: [
                    BarChartItem(
                      label: 'Approved',
                      value: ((dash['approved_count'] ?? 0) as num).toDouble(),
                      color: const Color(0xFF16865C),
                    ),
                    BarChartItem(
                      label: 'Pending',
                      value: ((dash['pending_count'] ?? 0) as num).toDouble(),
                      color: scheme.tertiary,
                    ),
                    BarChartItem(
                      label: 'Rejected',
                      value: ((dash['rejected_count'] ?? 0) as num).toDouble(),
                      color: scheme.error,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final usersBody = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Registered Accounts',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              FilledButton.icon(
                onPressed: _openUserManagement,
                icon: const Icon(Icons.manage_accounts_outlined, size: 18),
                label: const Text('Open Full Control'),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: admin.fetchUsers,
            child: admin.users.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(20),
                    children: const [
                      EmptyStateCard(
                        icon: Icons.people_outline,
                        title: 'No Users Found',
                        message: 'Registered platform users will appear here.',
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: admin.users.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final u = admin.users[idx] as Map<String, dynamic>;
                      final status = u['account_status']?.toString() ?? 'active';
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: scheme.primary.withValues(alpha: 0.14),
                            child: Icon(Icons.person, color: scheme.primary),
                          ),
                          title: Text(
                            u['full_name']?.toString() ?? 'User',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${u['email'] ?? ''} • Role: ${u['role'] ?? ''}',
                          ),
                          trailing: StatusBadge(
                            status: status == 'active'
                                ? (u['is_verified'] == true ? 'approved' : 'pending')
                                : status,
                          ),
                          onTap: _openUserManagement,
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );

    final deliveriesBody = RefreshIndicator(
      onRefresh: admin.fetchDeliveries,
      child: admin.deliveries.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(20),
              children: const [
                EmptyStateCard(
                  icon: Icons.local_shipping_outlined,
                  title: 'No Pending Delivery Tasks',
                  message: 'Unassigned pickup tasks will appear here for monitoring.',
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: admin.deliveries.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, idx) {
                final d = admin.deliveries[idx] as Map<String, dynamic>;
                return Card(
                  child: ListTile(
                    leading: Icon(Icons.local_shipping, color: scheme.tertiary),
                    title: Text(
                      'Delivery #${d['id']}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('Match ID: ${d['match_id']}'),
                    trailing: StatusBadge(status: d['status']?.toString() ?? 'assigned'),
                  ),
                );
              },
            ),
    );

    final pages = [overviewBody, usersBody, deliveriesBody];

    return SaasDashboardShell(
      portalTitle: l10n.adminDashboardTitle,
      roleLabel: 'Admin',
      roleIcon: Icons.admin_panel_settings,
      selectedIndex: _selectedIndex,
      onSelectIndex: (i) => setState(() => _selectedIndex = i),
      navItems: const [
        SaasNavItem(
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard,
          label: 'Overview',
        ),
        SaasNavItem(
          icon: Icons.people_outline,
          selectedIcon: Icons.people,
          label: 'Users',
        ),
        SaasNavItem(
          icon: Icons.local_shipping_outlined,
          selectedIcon: Icons.local_shipping,
          label: 'Deliveries',
        ),
      ],
      extraSidebarItems: [
        ListTile(
          leading: const Icon(Icons.manage_accounts_outlined),
          title: const Text('User Management', style: TextStyle(fontSize: 14)),
          onTap: _openUserManagement,
        ),
        ListTile(
          leading: const Icon(Icons.fact_check_outlined),
          title: Text(l10n.verificationListTitle, style: const TextStyle(fontSize: 14)),
          onTap: _openOrgVerification,
        ),
        ListTile(
          leading: const Icon(Icons.history),
          title: Text(l10n.verificationHistoryTitle, style: const TextStyle(fontSize: 14)),
          onTap: _openHistory,
        ),
      ],
      extraActions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAll),
      ],
      body: pages[_selectedIndex],
    );
  }
}
