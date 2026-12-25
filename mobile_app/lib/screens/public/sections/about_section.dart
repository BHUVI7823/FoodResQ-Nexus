import 'package:flutter/material.dart';

class AboutSection extends StatelessWidget {
  const AboutSection({super.key});

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 850;
    final scheme = Theme.of(context).colorScheme;
    const roles = [
      (Icons.storefront, 'Food Donors', 'Restaurants, hotels, supermarkets & grocery stores'),
      (Icons.home_work, 'Food Recipients', 'Verified homeless shelters, NGOs, orphanages & kitchens'),
      (Icons.delivery_dining, 'Volunteers', 'Pickup and safe delivery partners'),
      (Icons.admin_panel_settings, 'Administrators', 'Organization verification & impact monitoring'),
    ];

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: isWide ? 64 : 24, vertical: 56),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            children: [
              Text(
                'About FoodResQ Nexus',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Built to reduce avoidable food wastage and prioritize verified homeless shelters and communities in need.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 32),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                alignment: WrapAlignment.center,
                children: roles
                    .map(
                      (r) => SizedBox(
                        width: isWide ? 265 : double.infinity,
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(22),
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: scheme.primary.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(r.$1, size: 32, color: scheme.primary),
                                ),
                                const SizedBox(height: 12),
                                Text(r.$2, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 6),
                                Text(
                                  r.$3,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: scheme.onSurfaceVariant, height: 1.45),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
