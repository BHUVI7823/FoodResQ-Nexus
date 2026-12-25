import 'package:flutter/material.dart';

class HeroSection extends StatelessWidget {
  final VoidCallback onGetStarted;
  final VoidCallback? onLogin;
  final VoidCallback onLearnMore;
  final bool apiConnected;

  const HeroSection({
    super.key,
    required this.onGetStarted,
    required this.onLearnMore,
    this.onLogin,
    this.apiConnected = false,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isWide = width >= 920;
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final leftContent = Column(
      crossAxisAlignment: isWide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isDark ? scheme.primary.withValues(alpha: 0.18) : const Color(0xFFE5F5ED),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.verified_user, size: 15, color: scheme.primary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Verified Food Redistribution Platform',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : const Color(0xFF075B43),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Reducing Food Waste.\nFeeding Communities.',
          textAlign: isWide ? TextAlign.left : TextAlign.center,
          style: TextStyle(
            fontSize: isWide ? 44 : 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            height: 1.15,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'FoodResQ Nexus connects food donors with verified organizations, volunteers and communities in need through intelligent food redistribution.',
          textAlign: isWide ? TextAlign.left : TextAlign.center,
          style: TextStyle(
            fontSize: isWide ? 16.5 : 15,
            color: scheme.onSurfaceVariant,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: isWide ? WrapAlignment.start : WrapAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: onGetStarted,
              icon: const Icon(Icons.volunteer_activism_outlined),
              label: const Text('Donate Food'),
            ),
            OutlinedButton.icon(
              onPressed: onGetStarted,
              icon: const Icon(Icons.home_work_outlined),
              label: const Text('Find Food Support'),
            ),
            OutlinedButton.icon(
              onPressed: onGetStarted,
              icon: const Icon(Icons.delivery_dining_outlined),
              label: const Text('Become a Volunteer'),
            ),
          ],
        ),
      ],
    );

    final rightPanel = Card(
      child: Padding(
        padding: EdgeInsets.all(isWide ? 24 : 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Core Services',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: (apiConnected ? const Color(0xFF16865C) : const Color(0xFFE9A23B))
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: apiConnected ? const Color(0xFF16865C) : const Color(0xFFE9A23B),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        apiConnected ? 'SERVICE ONLINE' : 'READY',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: apiConnected ? const Color(0xFF16865C) : const Color(0xFFE9A23B),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _QuickServiceRow(
              icon: Icons.storefront_outlined,
              title: 'Donor Portal',
              subtitle: 'List safe surplus food & track distribution',
            ),
            const Divider(height: 18),
            _QuickServiceRow(
              icon: Icons.home_work_outlined,
              title: 'Recipient Support',
              subtitle: 'Request food & receive verified allocations',
            ),
            const Divider(height: 18),
            _QuickServiceRow(
              icon: Icons.delivery_dining_outlined,
              title: 'Volunteer Network',
              subtitle: 'Accept pickups & confirm safe delivery',
            ),
            const Divider(height: 18),
            _QuickServiceRow(
              icon: Icons.admin_panel_settings_outlined,
              title: 'Admin Oversight',
              subtitle: 'Verify organizations & manage user safety',
            ),
          ],
        ),
      ),
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 64 : 20,
        vertical: isWide ? 56 : 32,
      ),
      decoration: BoxDecoration(
        color: isDark ? scheme.surfaceContainerLowest : const Color(0xFFF7F9F8),
        border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 6, child: leftContent),
                    const SizedBox(width: 44),
                    Expanded(flex: 5, child: rightPanel),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    leftContent,
                    const SizedBox(height: 24),
                    rightPanel,
                  ],
                ),
        ),
      ),
    );
  }
}

class _QuickServiceRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _QuickServiceRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isDark ? scheme.primary.withValues(alpha: 0.16) : const Color(0xFFE5F5ED),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: scheme.primary, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
              Text(subtitle, style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant)),
            ],
          ),
        ),
      ],
    );
  }
}
