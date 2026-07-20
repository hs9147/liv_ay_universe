import 'package:flutter/material.dart';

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

/// 전자책(Phase 1)·웹툰/코믹스(Phase 2). Studio books 작업물의 소비 목적지.
class BooksScreen extends StatelessWidget {
  const BooksScreen({super.key});

  @override
  Widget build(BuildContext context) => const _SectionPlaceholder(
        title: 'Books',
        description: '전자책 · 웹툰 · 코믹스',
        phase: 'Phase 1 (전자책) · 2 (웹툰/코믹스)',
        icon: Icons.menu_book_outlined,
      );
}

/// 애니화·실사화 (Phase 4). 사건(event) 단위 영상 구성 — v3.0 §2.3.
class ReelsScreen extends StatelessWidget {
  const ReelsScreen({super.key});

  @override
  Widget build(BuildContext context) => const _SectionPlaceholder(
        title: 'Reels',
        description: '애니화 · 실사화',
        phase: 'Phase 4',
        icon: Icons.movie_outlined,
      );
}

/// 게임 (VN 제외 — VN은 frontend 앱). Unity as a Library 네이티브 임베드,
/// native 앱과 동일 성능 (결정 26). Phase 3.
class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) => const _SectionPlaceholder(
        title: 'Games',
        description: '게임 (Unity 네이티브 임베드 · VN 제외)',
        phase: 'Phase 3',
        icon: Icons.sports_esports_outlined,
      );
}

/// 작가 페이지 · 작품 페이지. 공식/팬 2차 창작 출처 명시 (결정 22). 상시.
class CommunityScreen extends StatelessWidget {
  const CommunityScreen({super.key});

  @override
  Widget build(BuildContext context) => const _SectionPlaceholder(
        title: 'Community',
        description: '작가 페이지 · 작품 페이지',
        phase: '상시',
        icon: Icons.people_outline,
      );
}

/// 굿즈(POD, 수수료 10% + 예치금 재고 판단 — 결정 24) · 경매(D-i). Phase 2.
class ShopScreen extends StatelessWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context) => const _SectionPlaceholder(
        title: 'Shop',
        description: '굿즈 판매 · 경매',
        phase: 'Phase 2',
        icon: Icons.storefront_outlined,
      );
}
