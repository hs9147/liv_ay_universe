import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../services/comments.dart';
import '../services/community.dart';
import 'comment_section.dart';
import 'community_work_tile.dart';

/// 작가 페이지 — 그 작가가 공개한 작품들 (결정 21).
///
/// 닿는 길은 둘이다: games 목록에서 만든 사람을 누르거나, community 탭 랜딩(작품
/// 목록)에서 작품을 눌러 작품 페이지로 간 뒤 거기서 작가 이름을 눌러 오는 것.
class AuthorScreen extends ConsumerWidget {
  const AuthorScreen({super.key, required this.authorUid});

  final String authorUid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final page = ref.watch(authorPageProvider(authorUid));

    return Scaffold(
      appBar: AppBar(title: Text(page.value?.nickname ?? l10n.authorTitle)),
      body: page.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(l10n.authorLoadFailed),
              TextButton(
                onPressed: () => ref.invalidate(authorPageProvider(authorUid)),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
        data: (data) {
          // 작품이 없어도 덧글은 있을 수 있다 — 발행을 내린 작가의 페이지가 그렇다.
          // 그래서 "공개된 작품이 없습니다"는 목록 자리의 문장이지 페이지 전체가 아니다.
          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              if (data.isEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: Text(l10n.noPublicWorks)),
                ),
              for (final work in data.works) CommunityWorkTile(work: work),
              CommentSection(
                target: authorTarget(authorUid),
                ownerUid: authorUid,
              ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }
}
