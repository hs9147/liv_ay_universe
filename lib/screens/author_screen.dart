import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../services/ai_provenance.dart';
import '../services/comments.dart';
import '../services/community.dart';
import 'comic_reader_screen.dart';
import 'comment_section.dart';
import 'community_work_tile.dart';
import 'content_notice.dart';
import 'ebook_reader_screen.dart';
import 'reels_screen.dart';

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
              // **없는 축은 아예 안 그린다**(총괄 확정 2026-08). 빈 제목만 남기면
              // 작가가 안 낸 것을 "낼 예정"처럼 보이게 한다.
              _Axis(
                title: l10n.tabEbooks,
                items: [
                  for (final b in data.ebooks)
                    _AxisTile(
                      title: b.title,
                      subtitle: l10n.chapterCount(b.chapterCount),
                      provenance: b.aiProvenance,
                      open: () => EbookReaderScreen(contentId: b.contentId),
                    ),
                ],
              ),
              _Axis(
                title: l10n.tabComics,
                items: [
                  for (final c in data.comics)
                    _AxisTile(
                      title: c.title,
                      subtitle: l10n.pageCount(c.pageCount),
                      provenance: c.aiProvenance,
                      open: () => ComicReaderScreen(contentId: c.contentId),
                    ),
                ],
              ),
              _Axis(
                title: l10n.tabReels,
                items: [
                  for (final r in data.reels)
                    _AxisTile(
                      title: r.title,
                      subtitle: reelLine(r, l10n),
                      provenance: r.aiProvenance,
                      open: () => ReelPlayerScreen(reel: r),
                    ),
                ],
              ),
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

/// 축 하나 — **비어 있으면 아무것도 그리지 않는다.**
class _Axis extends StatelessWidget {
  const _Axis({required this.title, required this.items});

  final String title;
  final List<Widget> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 4),
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        ...items,
      ],
    );
  }
}

class _AxisTile extends StatelessWidget {
  const _AxisTile({
    required this.title,
    required this.subtitle,
    required this.provenance,
    required this.open,
  });

  final String title;
  final String subtitle;
  final AiProvenance provenance;
  final Widget Function() open;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (subtitle.isNotEmpty) Text(subtitle),
            ContentNotice(provenance: provenance, dense: true),
          ],
        ),
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => open())),
      );
}
