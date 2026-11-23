import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../services/community.dart';
import '../services/society_worlds.dart';
import 'community_work_tile.dart';
import 'worlds_screen.dart';

/// 커뮤니티 탭 — 공개된 작품을 최신순으로 (결정 21).
///
/// 지금까지 이 탭은 자리표시자였다. games 목록에서 만든 사람을 눌러야만 작가·작품
/// 페이지에 닿을 수 있었고, 그 사실이 `AuthorScreen`의 옛 주석에 남아 있었다.
///
/// 서버 쪽은 새 목록 구현이 아니다 — `CommunityService.browse`가 `author_page`와
/// 같은 판정·투영을 쓴다. 여기서 다시 규칙을 쓰면 그게 결정 32가 막는 상태다.
class CommunityScreen extends ConsumerWidget {
  const CommunityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final works = ref.watch(browseWorksProvider);
    // society 주소가 없는 빌드에는 세계로 가는 입구 자체가 없다.
    final hasWorlds = ref.watch(societyBaseUrlProvider).isNotEmpty;

    final list = works.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(l10n.listLoadFailed),
            TextButton(
              onPressed: () => ref.invalidate(browseWorksProvider),
              child: Text(l10n.retry),
            ),
          ],
        ),
      ),
      data: (list) {
        if (list.isEmpty) {
          // 발행이 아직 하나도 등록되지 않은 것 — 오류가 아니다.
          return Center(child: Text(l10n.noPublicWorksYet));
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(browseWorksProvider),
          child: ListView.separated(
            itemCount: list.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) => CommunityWorkTile(work: list[i]),
          ),
        );
      },
    );

    return SafeArea(
      child: Column(
        children: [
          if (hasWorlds) ...[
            ListTile(
              leading: const Icon(Icons.public),
              title: Text(l10n.worldsTitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const WorldsScreen())),
            ),
            const Divider(height: 1),
          ],
          Expanded(child: list),
        ],
      ),
    );
  }
}
