import 'package:flutter/material.dart';

import '../../widgets/modern_ui.dart';

class ManageDonationsView extends StatelessWidget {
  final List<Map<String, dynamic>> donations;
  final Future<void> Function(int id) onCancel;
  final Future<void> Function(int id)? onRunMatching;

  const ManageDonationsView({
    super.key,
    required this.donations,
    required this.onCancel,
    this.onRunMatching,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (donations.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: const [
          EmptyStateCard(
            icon: Icons.inventory_2_outlined,
            title: 'No Donations Yet',
            message: 'Create your first food donation to see live tracking and matching.',
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: donations.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final d = donations[i];
        final id = (d['id'] as num).toInt();
        final status = (d['status'] ?? 'available').toString();
        final totalKg = (d['quantity_kg'] ?? 0).toDouble();
        final remKg = (d['remaining_quantity_kg'] ?? totalKg).toDouble();
        final expiresRaw = d['expires_at']?.toString();
        final expiresAt = expiresRaw != null ? DateTime.tryParse(expiresRaw) : null;
        final hoursLeft = expiresAt?.difference(DateTime.now().toUtc()).inHours;
        final isNearingExpiry = hoursLeft != null && hoursLeft >= 0 && hoursLeft <= 4;

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '#$id • ${d['food_name'] ?? 'Food'}',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                    ),
                    StatusBadge(status: status),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Total: ${totalKg.toStringAsFixed(1)} kg • Remaining: ${remKg.toStringAsFixed(1)} kg',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                ),
                Text(
                  'Category: ${d['category'] ?? ''} • Storage: ${d['storage_conditions'] ?? ''}',
                  style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                ),
                if (isNearingExpiry)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Nearing Expiry ($hoursLeft hrs left)',
                      style: TextStyle(color: scheme.tertiary, fontWeight: FontWeight.bold),
                    ),
                  ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    if (onRunMatching != null &&
                        (status == 'available' || status == 'partially_matched'))
                      OutlinedButton.icon(
                        onPressed: () => onRunMatching!(id),
                        icon: const Icon(Icons.auto_awesome, size: 18),
                        label: const Text('Run Priority Match'),
                      ),
                    if (status == 'available' || status == 'partially_matched' || status == 'matched')
                      TextButton.icon(
                        onPressed: () async {
                          final ok = await showConfirmDialog(
                            context,
                            title: 'Cancel Donation #$id?',
                            message: 'This will withdraw the donation from active matching.',
                            confirmLabel: 'Cancel Donation',
                            destructive: true,
                          );
                          if (ok) await onCancel(id);
                        },
                        icon: Icon(Icons.cancel_outlined, color: scheme.error),
                        label: Text('Cancel', style: TextStyle(color: scheme.error)),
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
}
