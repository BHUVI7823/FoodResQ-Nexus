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

class RecipientDashboardScreen extends StatefulWidget {
  const RecipientDashboardScreen({super.key});

  @override
  State<RecipientDashboardScreen> createState() =>
      _RecipientDashboardScreenState();
}

class _RecipientDashboardScreenState extends State<RecipientDashboardScreen> {
  final ApiClient _api = ApiClient();
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  int _selectedIndex = 0;
  bool _loading = false;
  bool _submitting = false;
  List<dynamic> _availableDonations = [];
  List<dynamic> _myRequests = [];
  List<dynamic> _myAllocations = [];

  final _qtyCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  int _urgency = 3;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final token = await _storage.read(key: 'access_token');
      if (token == null) return;
      final results = await Future.wait([
        _api.getList('/donations/available', token: token),
        _api.getList('/recipient-requests/me', token: token),
        _api.getList('/recipient-requests/allocations/me', token: token),
      ]);
      if (mounted) {
        setState(() {
          _availableDonations = results[0];
          _myRequests = results[1];
          _myAllocations = results[2];
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitRequest() async {
    final scheme = Theme.of(context).colorScheme;
    final qty = double.tryParse(_qtyCtrl.text.trim());
    if (qty == null || qty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Enter a valid quantity (> 0 kg).'),
          backgroundColor: scheme.error,
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final token = await _storage.read(key: 'access_token');
      await _api.post(
        '/recipient-requests',
        {
          'requested_kg': qty,
          'urgency_level': _urgency,
          'notes': _notesCtrl.text.trim(),
        },
        token: token,
      );
      _qtyCtrl.clear();
      _notesCtrl.clear();
      await _loadData();
      if (mounted) {
        setState(() => _selectedIndex = 3);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Food request submitted.'),
            backgroundColor: scheme.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: scheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    final pages = [
      _buildOverview(),
      _buildAvailableDonations(),
      _buildRequestForm(),
      _buildMyRequestsAndAllocations(),
    ];

    return SaasDashboardShell(
      portalTitle: 'Recipient Dashboard',
      roleLabel: 'Recipient',
      roleIcon: Icons.home_work,
      selectedIndex: _selectedIndex,
      onSelectIndex: (i) => setState(() => _selectedIndex = i),
      navItems: const [
        SaasNavItem(
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard,
          label: 'Home',
        ),
        SaasNavItem(
          icon: Icons.fastfood_outlined,
          selectedIcon: Icons.fastfood,
          label: 'Available',
        ),
        SaasNavItem(
          icon: Icons.add_shopping_cart_outlined,
          selectedIcon: Icons.add_shopping_cart,
          label: 'Request',
        ),
        SaasNavItem(
          icon: Icons.assignment_outlined,
          selectedIcon: Icons.assignment,
          label: 'Tracking',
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
        IconButton(icon: const Icon(Icons.refresh), onPressed: _loadData),
      ],
      body: _loading && _availableDonations.isEmpty && _myRequests.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : pages[_selectedIndex],
    );
  }

  Widget _buildOverview() {
    final scheme = Theme.of(context).colorScheme;
    final isDesktop = MediaQuery.of(context).size.width >= 960;
    final name = context.watch<AuthProvider>().user?['full_name']?.toString() ?? 'Partner';
    final allocatedKg = _myAllocations.fold<double>(
      0.0,
      (s, a) => s + (((a as Map)['allocated_kg'] ?? 0) as num).toDouble(),
    );

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          WelcomeBanner(
            greeting: 'Welcome, $name',
            subtitle: 'Request food support and track verified deliveries.',
            roleLabel: 'Recipient',
            roleIcon: Icons.home_work,
            actions: [
              FilledButton.icon(
                onPressed: () => setState(() => _selectedIndex = 2),
                icon: const Icon(Icons.add),
                label: const Text('Request Food'),
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() => _selectedIndex = 1),
                icon: const Icon(Icons.fastfood_outlined),
                label: const Text('Available Food'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Recipient Services',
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
                title: 'Request Food',
                subtitle: 'Submit new request',
                icon: Icons.add_shopping_cart_outlined,
                onTap: () => setState(() => _selectedIndex = 2),
              ),
              ServiceTile(
                title: 'Available Food',
                subtitle: '${_availableDonations.length} donations',
                icon: Icons.fastfood_outlined,
                onTap: () => setState(() => _selectedIndex = 1),
              ),
              ServiceTile(
                title: 'My Requests',
                subtitle: '${_myRequests.length} submitted',
                icon: Icons.assignment_outlined,
                onTap: () => setState(() => _selectedIndex = 3),
              ),
              ServiceTile(
                title: 'Allocation Status',
                subtitle: '${_myAllocations.length} allocated',
                icon: Icons.inventory_outlined,
                onTap: () => setState(() => _selectedIndex = 3),
              ),
              ServiceTile(
                title: 'Organization',
                subtitle: 'Verification status',
                icon: Icons.business_outlined,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const OrgDetailsScreen()),
                ),
              ),
              ServiceTile(
                title: 'My Profile',
                subtitle: 'Settings & roles',
                icon: Icons.person_outline,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                ),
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
                label: 'Available Food',
                value: '${_availableDonations.length}',
                icon: Icons.fastfood,
                accentColor: scheme.primary,
              ),
              StatTile(
                label: 'My Requests',
                value: '${_myRequests.length}',
                icon: Icons.assignment,
                accentColor: scheme.tertiary,
              ),
              StatTile(
                label: 'Allocations',
                value: '${_myAllocations.length}',
                icon: Icons.local_shipping,
                accentColor: scheme.secondary,
              ),
              StatTile(
                label: 'Allocated Weight',
                value: '${allocatedKg.toStringAsFixed(1)} kg',
                icon: Icons.scale,
                accentColor: scheme.primary,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAvailableDonations() {
    final scheme = Theme.of(context).colorScheme;
    if (_availableDonations.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          EmptyStateCard(
            icon: Icons.fastfood_outlined,
            title: 'No Available Donations',
            message: 'Submit a food request so priority matching notifies you when food arrives.',
            actionLabel: 'Request Food',
            onAction: () => setState(() => _selectedIndex = 2),
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: _availableDonations.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final d = _availableDonations[i] as Map<String, dynamic>;
        return Card(
          child: ListTile(
            leading: Icon(Icons.fastfood, color: scheme.primary, size: 28),
            title: Text(
              d['food_name']?.toString() ?? 'Food',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              'Remaining: ${d['remaining_quantity_kg']} kg • Category: ${d['category']}',
            ),
            trailing: StatusBadge(status: d['status']?.toString() ?? 'available'),
          ),
        );
      },
    );
  }

  Widget _buildRequestForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Request Food Support',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _qtyCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Quantity Needed (kg)',
                      prefixIcon: Icon(Icons.scale),
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    initialValue: _urgency,
                    decoration: const InputDecoration(
                      labelText: 'Urgency Level (1 = Low, 5 = Critical)',
                      prefixIcon: Icon(Icons.priority_high),
                    ),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('1 - Low')),
                      DropdownMenuItem(value: 2, child: Text('2 - Normal')),
                      DropdownMenuItem(value: 3, child: Text('3 - Moderate')),
                      DropdownMenuItem(value: 4, child: Text('4 - High')),
                      DropdownMenuItem(value: 5, child: Text('5 - Critical')),
                    ],
                    onChanged: (v) => setState(() => _urgency = v ?? 3),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Dietary / Shelter Notes',
                      prefixIcon: Icon(Icons.notes),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _submitting ? null : _submitRequest,
                      icon: _submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send),
                      label: const Text('Submit Food Request'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMyRequestsAndAllocations() {
    if (_myRequests.isEmpty && _myAllocations.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          EmptyStateCard(
            icon: Icons.assignment_outlined,
            title: 'No Requests Yet',
            message: 'Create a request to receive allocated surplus food.',
            actionLabel: 'Request Food',
            onAction: () => setState(() => _selectedIndex = 2),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'My Requests',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        for (final r in _myRequests)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text(
                '${r['requested_kg']} kg • Urgency ${r['urgency_level']}/5',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(r['notes']?.toString() ?? 'No notes'),
              trailing: StatusBadge(status: r['status']?.toString() ?? 'open'),
            ),
          ),
        const SizedBox(height: 16),
        const Text(
          'Allocated Quantities & Delivery Status',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        for (final a in _myAllocations)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text(
                'Allocated: ${a['allocated_kg']} kg (Donation #${a['donation_id']})',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('Priority Score: ${a['priority_score']}'),
              trailing: StatusBadge(status: a['status']?.toString() ?? 'allocated'),
            ),
          ),
      ],
    );
  }
}
