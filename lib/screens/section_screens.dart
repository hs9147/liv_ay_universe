import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';

/// 섹션 플레이스홀더 — Phase별 실장 전 골격 (universe/monetization §1·§5).
class _SectionPlaceholder extends StatelessWidget {
  const _SectionPlaceholder({
    required this.title,
    required this.description,
    required this.phase,
    required this.icon,
  });

  final String title;
  final String description;
  final String phase;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(title, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                description,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ),
            const SizedBox(height: 12),
            Chip(label: Text(phase)),
          ],
        ),
      ),
    );
  }
}

/// 굿즈(POD, 수수료 10% + 예치금 재고 판단 — 결정 24) · 경매(D-i). Phase 2.
class ShopScreen extends StatelessWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context) => _SectionPlaceholder(
        title: 'Shop',
        description: AppLocalizations.of(context).shopDescription,
        phase: 'Phase 2',
        icon: Icons.storefront_outlined,
      );
}
