import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/accessible_widgets.dart';
import '../../widgets/modern_ui.dart';
import '../../widgets/saas_dashboard_shell.dart';
import '../settings_screen.dart';

class VolunteerDashboardScreen extends StatefulWidget {
  const VolunteerDashboardScreen({super.key});

  @override
  State<VolunteerDashboardScreen> createState() =>
      _VolunteerDashboardScreenState();
}

class _VolunteerDashboardScreenState extends State<VolunteerDashboardScreen> {
  final ApiClient _api = ApiClient();
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  int _selectedIndex = 0;
  bool _loading = false;
  List<dynamic> _available = [];
  List<dynamic> _myDeliveries = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final token = await _storage.read(key: 'access_token');
      if (token == null) return;
      final res = await Future.wait([
        _api.getList('/deliveries/available', token: token),
        _api.getList('/deliveries/me', token: token),
      ]);
      if (mounted) {
        setState(() {
          _available = res[0];
          _myDeliveries = res[1];
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _acceptDelivery(int id) async {
    final scheme = Theme.of(context).colorScheme;
    final ok = await showConfirmDialog(
      context,
      title: 'Accept Delivery #$id?',
      message: 'Confirm that you are available to pick up and deliver this food allocation.',
      confirmLabel: 'Accept Task',
    );
    if (!ok) return;
    try {
      final token = await _storage.read(key: 'access_token');
      await _api.post('/deliveries/$id/accept', {}, token: token);
      await _loadData();
      if (mounted) {
        setState(() => _selectedIndex = 1);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Accepted Delivery #$id'),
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
    }
  }

  Future<void> _updateStatus(int id, String status) async {
    final scheme = Theme.of(context).colorScheme;
    final actionLabel = status == 'in_transit' ? 'Mark Picked Up' : 'Confirm Delivery';
    final ok = await showConfirmDialog(
      context,
      title: '$actionLabel (#$id)?',
      message: status == 'delivered'
          ? 'Confirm that the food has been safely delivered to the recipient organization.'
          : 'Confirm that you have picked up the food from the donor.',
      confirmLabel: actionLabel,
    );
    if (!ok) return;
    try {
      final token = await _storage.read(key: 'access_token');
      await _api.patch('/deliveries/$id/status', {'status': status}, token: token);
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Delivery #$id updated to ${status.replaceAll('_', ' ')}'),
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDesktop = MediaQuery.of(context).size.width >= 960;

    final activeDeliveries =
        _myDeliveries.where((d) => d['status'] != 'delivered').toList();
    final completedDeliveries =
        _myDeliveries.where((d) => d['status'] == 'delivered').toList();

    final pages = [
      _buildAvailableTasks(scheme),
      _buildMyDeliveries(activeDeliveries, scheme),
      _buildCompletedHistory(completedDeliveries, scheme),
    ];

    return SaasDashboardShell(
      portalTitle: 'Volunteer Dashboard',
      roleLabel: 'Volunteer',
      roleIcon: Icons.delivery_dining,
      selectedIndex: _selectedIndex,
      onSelectIndex: (i) => setState(() => _selectedIndex = i),
      navItems: const [
        SaasNavItem(
          icon: Icons.assignment_turned_in_outlined,
          selectedIcon: Icons.assignment_turned_in,
          label: 'Available',
        ),
        SaasNavItem(
          icon: Icons.local_shipping_outlined,
          selectedIcon: Icons.local_shipping,
          label: 'Assigned',
        ),
        SaasNavItem(
          icon: Icons.history,
          selectedIcon: Icons.history,
          label: 'Completed',
        ),
      ],
      extraActions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: _loadData),
      ],
      body: _loading && _available.isEmpty && _myDeliveries.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                  child: WelcomeBanner(
                    greeting:
                        'Welcome, ${context.watch<AuthProvider>().user?['full_name'] ?? 'Volunteer'}',
                    subtitle: 'Accept nearby pickups and confirm safe deliveries.',
                    roleLabel: 'Volunteer',
                    roleIcon: Icons.delivery_dining,
                    actions: [
                      FilledButton.icon(
                        onPressed: () => setState(() => _selectedIndex = 1),
                        icon: const Icon(Icons.local_shipping_outlined),
                        label: const Text('My Deliveries'),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: GridView.count(
                    crossAxisCount: isDesktop ? 4 : 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: isDesktop ? 2.1 : 1.55,
                    children: [
                      ServiceTile(
                        title: 'Available Pickups',
                        subtitle: '${_available.length} open',
                        icon: Icons.pending_actions_outlined,
                        onTap: () => setState(() => _selectedIndex = 0),
                      ),
                      ServiceTile(
                        title: 'Active Deliveries',
                        subtitle: '${activeDeliveries.length} assigned',
                        icon: Icons.local_shipping_outlined,
                        onTap: () => setState(() => _selectedIndex = 1),
                      ),
                      ServiceTile(
                        title: 'Completed',
                        subtitle: '${completedDeliveries.length} done',
                        icon: Icons.check_circle_outline,
                        onTap: () => setState(() => _selectedIndex = 2),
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
                ),
                Expanded(child: pages[_selectedIndex]),
              ],
            ),
    );
  }

  Widget _buildAvailableTasks(ColorScheme scheme) {
    if (_available.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: const [
          EmptyStateCard(
            icon: Icons.delivery_dining_outlined,
            title: 'No Open Pickup Tasks',
            message: 'New volunteer delivery tasks will appear here once donations are matched.',
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: _available.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final d = _available[i] as Map<String, dynamic>;
        final id = (d['id'] as num).toInt();
        return Card(
          child: ListTile(
            leading: Icon(Icons.local_shipping, color: scheme.primary),
            title: Text(
              'Delivery Task #$id',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              'Match #${d['match_id']} • Follow hygiene & cold-chain pickup instructions',
            ),
            trailing: FilledButton(
              onPressed: () => _acceptDelivery(id),
              child: const Text('Accept'),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMyDeliveries(List<dynamic> active, ColorScheme scheme) {
    if (active.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: const [
          EmptyStateCard(
            icon: Icons.local_shipping_outlined,
            title: 'No Active Deliveries',
            message: 'Accept a task from Available Pickups to begin delivery.',
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: active.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final d = active[i] as Map<String, dynamic>;
        final id = (d['id'] as num).toInt();
        final status = d['status']?.toString() ?? 'assigned';
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Delivery #$id (Match #${d['match_id']})',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    StatusBadge(status: status),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Pickup: Verify packaging & temperature • Destination: Recipient Organization',
                  style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  children: [
                    if (status == 'assigned')
                      FilledButton.icon(
                        onPressed: () => _updateStatus(id, 'in_transit'),
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Mark Picked Up'),
                      ),
                    if (status == 'in_transit' || status == 'assigned')
                      FilledButton.icon(
                        onPressed: () => _updateStatus(id, 'delivered'),
                        style: FilledButton.styleFrom(
                          backgroundColor: scheme.secondary,
                          foregroundColor: scheme.onSecondary,
                        ),
                        icon: const Icon(Icons.check_circle),
                        label: const Text('Confirm Delivery'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompletedHistory(List<dynamic> completed, ColorScheme scheme) {
    if (completed.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: const [
          EmptyStateCard(
            icon: Icons.history,
            title: 'No Completed Deliveries Yet',
            message: 'Completed deliveries will be recorded here.',
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: completed.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final d = completed[i] as Map<String, dynamic>;
        return Card(
          child: ListTile(
            leading: Icon(Icons.verified, color: scheme.primary),
            title: Text(
              'Delivery #${d['id']} (Match #${d['match_id']})',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text('Delivered at: ${d['delivery_time'] ?? 'Completed'}'),
            trailing: const StatusBadge(status: 'delivered'),
          ),
        );
      },
    );
  }
}
