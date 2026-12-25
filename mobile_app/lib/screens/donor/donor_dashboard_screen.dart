import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/accessible_widgets.dart';
import '../../widgets/modern_ui.dart';
import '../../widgets/saas_dashboard_shell.dart';
import '../organization/org_details_screen.dart';
import '../settings_screen.dart';
import 'add_donation_view.dart';
import 'manage_donations_view.dart';

class DonorDashboardScreen extends StatefulWidget {
  const DonorDashboardScreen({super.key});

  @override
  State<DonorDashboardScreen> createState() => _DonorDashboardScreenState();
}

class _DonorDashboardScreenState extends State<DonorDashboardScreen> {
  final ApiClient _api = ApiClient();
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  int _selectedIndex = 0;
  bool _loading = false;
  List<Map<String, dynamic>> _donations = [];

  @override
  void initState() {
    super.initState();
    _loadDonations();
  }

  Future<void> _loadDonations() async {
    setState(() => _loading = true);
    try {
      final token = await _storage.read(key: 'access_token');
      if (token == null) return;
      final list = await _api.getList('/donations/me', token: token);
      if (mounted) {
        setState(() {
          _donations = list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool> _createDonation(Map<String, dynamic> payload) async {
    final scheme = Theme.of(context).colorScheme;
    try {
      final token = await _storage.read(key: 'access_token');
      if (token == null) return false;
      await _api.post('/donations', payload, token: token);
      await _loadDonations();
      if (mounted) {
        setState(() => _selectedIndex = 2);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Food donation published!'),
            backgroundColor: scheme.primary,
          ),
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: scheme.error),
        );
      }
      return false;
    }
  }

  Future<void> _cancelDonation(int id) async {
    final scheme = Theme.of(context).colorScheme;
    try {
      final token = await _storage.read(key: 'access_token');
      if (token == null) return;
      await _api.patch('/donations/$id/cancel', {}, token: token);
      await _loadDonations();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: const Text('Donation cancelled.'), backgroundColor: scheme.primary),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: scheme.error),
        );
      }
    }
  }

  Future<void> _runMatching(int id) async {
    final scheme = Theme.of(context).colorScheme;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Run Priority Matching',
      message: 'Allocate available food from Donation #$id to highest-priority verified recipients?',
      confirmLabel: 'Match Now',
    );
    if (!confirmed) return;
    try {
      final token = await _storage.read(key: 'access_token');
      if (token == null) return;
      await _api.post('/matching/run/$id', {}, token: token);
      await _loadDonations();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: const Text('Priority matching completed!'), backgroundColor: scheme.primary),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: scheme.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    final pages = [
      _DonorOverview(
        donorName: context.watch<AuthProvider>().user?['full_name']?.toString() ?? 'Donor',
        donations: _donations,
        loading: _loading,
        onRefresh: _loadDonations,
        onAddTap: () => setState(() => _selectedIndex = 1),
        onManageTap: () => setState(() => _selectedIndex = 2),
        onOpenOrg: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const OrgDetailsScreen()),
        ),
        onOpenSettings: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SettingsScreen()),
        ),
      ),
      AddDonationView(onSubmit: _createDonation),
      ManageDonationsView(
        donations: _donations,
        onCancel: _cancelDonation,
        onRunMatching: _runMatching,
      ),
    ];

    return SaasDashboardShell(
      portalTitle: 'Donor Dashboard',
      roleLabel: 'Donor',
      roleIcon: Icons.storefront,
      selectedIndex: _selectedIndex,
      onSelectIndex: (i) => setState(() => _selectedIndex = i),
      navItems: const [
        SaasNavItem(
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard,
          label: 'Home',
        ),
        SaasNavItem(
          icon: Icons.add_circle_outline,
          selectedIcon: Icons.add_circle,
          label: 'Donate',
        ),
        SaasNavItem(
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2,
          label: 'My Donations',
        ),
      ],
      extraSidebarItems: [
        ListTile(
          leading: const Icon(Icons.business_outlined),
          title: Text(l10n.orgDetailsTitle, style: const TextStyle(fontSize: 14)),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const OrgDetailsScreen()),
          ),
        ),
      ],
      extraActions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: _loadDonations),
      ],
      body: pages[_selectedIndex],
    );
  }
}

class _DonorOverview extends StatelessWidget {
  final String donorName;
  final List<Map<String, dynamic>> donations;
  final bool loading;
  final Future<void> Function() onRefresh;
  final VoidCallback onAddTap;
  final VoidCallback onManageTap;
  final VoidCallback onOpenOrg;
  final VoidCallback onOpenSettings;

  const _DonorOverview({
    required this.donorName,
    required this.donations,
    required this.loading,
    required this.onRefresh,
    required this.onAddTap,
    required this.onManageTap,
    required this.onOpenOrg,
    required this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDesktop = MediaQuery.of(context).size.width >= 960;
    final activeCount = donations
        .where((d) => ['available', 'partially_matched', 'matched'].contains(d['status']))
        .length;
    final deliveredCount = donations.where((d) => d['status'] == 'delivered').length;
    final totalKg = donations.fold<double>(
      0.0,
      (sum, d) => sum + ((d['quantity_kg'] ?? 0) as num).toDouble(),
    );
    final remainingKg = donations.fold<double>(
      0.0,
      (sum, d) => sum + ((d['remaining_quantity_kg'] ?? 0) as num).toDouble(),
    );
    final allocatedKg = (totalKg - remainingKg).clamp(0.0, totalKg);

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          WelcomeBanner(
            greeting: 'Welcome, $donorName',
            subtitle: 'Donate surplus food and track verified distribution.',
            roleLabel: 'Donor',
            roleIcon: Icons.storefront,
            actions: [
              FilledButton.icon(
                onPressed: onAddTap,
                icon: const Icon(Icons.add),
                label: const Text('Donate Food'),
              ),
              OutlinedButton.icon(
                onPressed: onManageTap,
                icon: const Icon(Icons.inventory_2_outlined),
                label: const Text('My Donations'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (loading)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: LinearProgressIndicator(minHeight: 3),
            ),
          const Text(
            'Donor Services',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: isDesktop ? 3 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: isDesktop ? 1.7 : 1.2,
            children: [
              ServiceTile(
                title: 'Donate Food',
                subtitle: 'Add surplus food',
                icon: Icons.add_circle_outline,
                onTap: onAddTap,
              ),
              ServiceTile(
                title: 'My Donations',
                subtitle: '$activeCount active',
                icon: Icons.inventory_2_outlined,
                onTap: onManageTap,
              ),
              ServiceTile(
                title: 'Donation History',
                subtitle: '$deliveredCount delivered',
                icon: Icons.history,
                onTap: onManageTap,
              ),
              ServiceTile(
                title: 'Track Distribution',
                subtitle: 'Allocation status',
                icon: Icons.local_shipping_outlined,
                onTap: onManageTap,
              ),
              ServiceTile(
                title: 'Organization',
                subtitle: 'Verification details',
                icon: Icons.business_outlined,
                onTap: onOpenOrg,
              ),
              ServiceTile(
                title: 'My Profile',
                subtitle: 'Settings & roles',
                icon: Icons.person_outline,
                onTap: onOpenSettings,
              ),
            ],
          ),
          const SizedBox(height: 20),
          GridView.count(
            crossAxisCount: MediaQuery.of(context).size.width >= 760 ? 4 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.25,
            children: [
              StatTile(
                label: 'Total Donations',
                value: '${donations.length}',
                icon: Icons.inventory,
                accentColor: scheme.primary,
              ),
              StatTile(
                label: 'Active Donations',
                value: '$activeCount',
                icon: Icons.schedule,
                accentColor: scheme.tertiary,
              ),
              StatTile(
                label: 'Total Donated',
                value: '${totalKg.toStringAsFixed(1)} kg',
                icon: Icons.scale,
                accentColor: scheme.secondary,
              ),
              StatTile(
                label: 'Remaining / Delivered',
                value: '${remainingKg.toStringAsFixed(1)} kg / $deliveredCount',
                icon: Icons.local_shipping,
                accentColor: scheme.primary,
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (donations.isNotEmpty) ...[
            DonutRingChartCard(
              title: 'Food Redistribution Split (kg)',
              centerLabel: 'Total kg',
              segments: [
                BarChartItem(label: 'Allocated / Delivered', value: allocatedKg, color: const Color(0xFF16865C)),
                BarChartItem(label: 'Remaining Available', value: remainingKg, color: scheme.primary),
              ],
            ),
            const SizedBox(height: 20),
          ],
          if (donations.isEmpty && !loading)
            EmptyStateCard(
              icon: Icons.volunteer_activism,
              title: 'Ready to Donate Surplus Food?',
              message: 'Publish safe surplus food and match with verified shelters.',
              actionLabel: 'Create Food Donation',
              onAction: onAddTap,
            )
          else ...[
            const Text(
              'Recent Donations',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            for (final d in donations.take(5))
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: Icon(Icons.fastfood, color: scheme.primary),
                  title: Text(
                    d['food_name']?.toString() ?? 'Food',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'Total: ${d['quantity_kg']} kg • Remaining: ${d['remaining_quantity_kg']} kg',
                  ),
                  trailing: StatusBadge(status: d['status']?.toString() ?? 'available'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
