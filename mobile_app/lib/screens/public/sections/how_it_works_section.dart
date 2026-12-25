import 'package:flutter/material.dart';

class HowItWorksSection extends StatelessWidget {
  const HowItWorksSection({super.key});

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 850;
    final scheme = Theme.of(context).colorScheme;
    const steps = [
      ('1. Predict', Icons.auto_graph, 'ML forecasts food demand and potential surplus.'),
      ('2. Donate', Icons.fastfood, 'Donors list safe, unexpired surplus food.'),
      ('3. Match', Icons.handshake, 'Priority engine matches verified homeless shelters first.'),
      ('4. Deliver', Icons.local_shipping, 'Volunteers collect and deliver food with live tracking.'),
    ];

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: isWide ? 64 : 24, vertical: 56),
      color: scheme.surfaceContainerLow,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            children: [
              Text(
                'How It Works',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'From surplus prediction to verified community delivery in four steps.',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 15),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                alignment: WrapAlignment.center,
                children: steps
                    .map(
                      (s) => SizedBox(
                        width: isWide ? 265 : double.infinity,
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(22),
                            child: Column(
                              children: [
                                CircleAvatar(
                                  radius: 28,
                                  backgroundColor: scheme.primary.withValues(alpha: 0.16),
                                  child: Icon(s.$2, size: 28, color: scheme.primary),
                                ),
                                const SizedBox(height: 14),
                                Text(s.$1, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 8),
                                Text(
                                  s.$3,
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
