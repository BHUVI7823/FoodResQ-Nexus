import 'package:flutter/material.dart';

class FeaturesSection extends StatelessWidget {
  const FeaturesSection({super.key});

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 850;
    final scheme = Theme.of(context).colorScheme;
    const features = [
      (Icons.trending_up, 'AI Demand Prediction', 'Forecasts food demand from historical sales and seasonal patterns.'),
      (Icons.inventory_2, 'Surplus Identification', 'Estimates surplus food early so donations are planned in time.'),
      (Icons.verified_user, 'Priority Shelter Matching', 'Prioritizes verified homeless shelters and organizations serving shelterless people.'),
      (Icons.health_and_safety, 'Food Safety & Expiry', 'Blocks expired or unverified food from entering distribution.'),
      (Icons.pie_chart, 'Partial Food Allocation', 'Splits large donations across multiple eligible recipients.'),
      (Icons.record_voice_over, '5 Languages & Voice', 'Supports English, Tamil, Telugu, Kannada, and Malayalam with TTS/STT.'),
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
                'Platform Features',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Built for social-impact scale, security, and accessibility.',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 15),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                alignment: WrapAlignment.center,
                children: features
                    .map(
                      (f) => SizedBox(
                        width: isWide ? 360 : double.infinity,
                        child: Card(
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(18),
                            leading: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: scheme.primary.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(f.$1, size: 28, color: scheme.primary),
                            ),
                            title: Text(f.$2, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(f.$3, style: TextStyle(color: scheme.onSurfaceVariant)),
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
