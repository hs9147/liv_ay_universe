import 'package:flutter/material.dart';

import 'games_screen.dart';
import 'section_screens.dart';

/// 5개 섹션 하단 탭 셸 (universe/monetization §1 — 총괄 확정 2026-07).
/// books(전자책·웹툰·코믹스) · reels(애니화·실사화) · games(VN 제외, Unity as a
/// Library 네이티브 임베드 — 결정 26) · community(작가/작품 페이지) · shop(굿즈·경매).
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _screens = <Widget>[
    BooksScreen(),
    ReelsScreen(),
    GamesScreen(),
    CommunityScreen(),
    ShopScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), label: 'Books'),
          NavigationDestination(icon: Icon(Icons.movie_outlined), label: 'Reels'),
          NavigationDestination(icon: Icon(Icons.sports_esports_outlined), label: 'Games'),
          NavigationDestination(icon: Icon(Icons.people_outline), label: 'Community'),
          NavigationDestination(icon: Icon(Icons.storefront_outlined), label: 'Shop'),
        ],
      ),
    );
  }
}
