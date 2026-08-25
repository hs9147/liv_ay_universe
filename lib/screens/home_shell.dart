import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../services/auth.dart';
import '../services/ui_locale.dart';
import 'books_screen.dart';
import 'comment_settings_screen.dart';
import 'community_landing_screen.dart';
import 'games_screen.dart';
import 'my_works_screen.dart';
import 'reels_screen.dart';
import 'section_screens.dart';
import 'sign_in_screen.dart';

/// 5개 섹션 하단 탭 셸 (universe/monetization §1 — 총괄 확정 2026-07).
/// books(전자책 — 웹툰·코믹스는 D-f 대기) · reels(애니화·실사화, D-f 대기) ·
/// games(VN 제외, Unity as a Library 네이티브 임베드 — 결정 26) ·
/// community(작가/작품 페이지) · shop(굿즈·경매).
///
/// 상단에 계정 버튼 하나를 둔다. 둘러보기는 로그인 없이 되므로(결정 33) 이 앱에서
/// 계정이 보이는 자리는 여기뿐이고, **로그인한 사람이 나갈 자리도 여기뿐이다.**
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;

  static const _screens = <Widget>[
    BooksScreen(),
    ReelsScreen(),
    GamesScreen(),
    CommunityScreen(),
    ShopScreen(),
  ];

  Future<void> _account() async {
    final l10n = AppLocalizations.of(context);
    final user = ref.read(authUserProvider).value;
    if (user == null) {
      await Navigator.of(context)
          .push<bool>(MaterialPageRoute(builder: (_) => const SignInScreen()));
      return;
    }

    // 로그인한 사람에게는 할 일이 셋이다 — 내 서재(전자책 공개 전환), 덧글 설정,
    // 그리고 로그아웃. 이 앱에서 계정이 보이는 자리는 여기뿐이다.
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(l10n.myPublications),
              onTap: () => Navigator.of(ctx).pop('books'),
            ),
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline),
              title: Text(l10n.commentSettings),
              onTap: () => Navigator.of(ctx).pop('comments'),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: Text(l10n.signOut),
              onTap: () => Navigator.of(ctx).pop('logout'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;

    if (action == 'books') {
      await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const MyWorksScreen()));
      return;
    }
    if (action == 'comments') {
      await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const CommentSettingsScreen()));
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        // 로그인한 계정을 보여 준다 — 어느 계정에서 나가는지 모르고 누르게 하지 않는다.
        content: Text(l10n.signOutConfirm(user.email ?? l10n.signedInAs)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.cancel)),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.signOut)),
        ],
      ),
    );
    if (confirmed != true) return;

    await signOut();
    if (!mounted) return;
    // 목록은 로그인 없이도 읽히므로 다시 불러올 것이 없다. 나갔다는 사실만 말한다.
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.signedOut)));
  }

  /// 언어 고르기 — **로그인과 무관하다.** 둘러보기가 로그인 없이 되므로(결정 33)
  /// 계정 시트 안에 넣으면 로그인하지 않은 사람은 언어를 못 바꾼다.
  Future<void> _language() async {
    final current = ref.read(uiLocaleProvider).languageCode;
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in _languageNames.entries)
              ListTile(
                title: Text(entry.value),
                trailing: entry.key == current ? const Icon(Icons.check) : null,
                onTap: () => Navigator.of(ctx).pop(entry.key),
              ),
          ],
        ),
      ),
    );
    if (picked == null || picked == current) return;
    await ref.read(uiLocaleProvider.notifier).setLocale(Locale(picked));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final signedIn = ref.watch(authUserProvider).value != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Liv-ay'),
        actions: [
          IconButton(
            onPressed: _language,
            tooltip: 'Language',
            icon: const Icon(Icons.language),
          ),
          IconButton(
            onPressed: _account,
            tooltip: signedIn ? l10n.signOut : l10n.signIn,
            icon: Icon(signedIn ? Icons.logout : Icons.login),
          ),
        ],
      ),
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

/// 언어 이름은 **그 언어로** 적는다 — 지금 화면이 무슨 언어든 자기 언어를 찾을 수
/// 있어야 한다. 'Korean'이라고 적으면 영어를 읽는 사람만 찾는다.
const _languageNames = {
  'ko': '한국어',
  'en': 'English',
  'ja': '日本語',
  'zh': '中文',
};
