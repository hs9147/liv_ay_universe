import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../services/comments.dart';
import '../services/community.dart';
import 'content_notice.dart';
import 'author_screen.dart';
import 'comment_section.dart';

/// 작품 페이지 — 읽는 사람이 보는 면 (결정 21).
///
/// **읽기 시작하는 자리가 아니다.** VN 본편은 frontend 앱이 열고, universe는 열람
/// 표면만 갖는다. 여기에 "읽기" 버튼을 두면 이 앱에 없는 런타임을 약속하게 된다 —
/// games 목록이 실행 대신 한 줄로 상태를 말하는 것과 같은 판단이다.
///
/// 작가 이름을 누르면 작가 페이지로 간다. 예전에는 이 길을 일부러 안 뒀다 — 여기 오는
/// 길 자체가 작가 페이지뿐이라 뒤로 가면 그만이었다. 커뮤니티 탭 랜딩(작품 목록)이
/// 생기면서 그 전제가 깨졌다 — 이제 작가 페이지를 거치지 않고 바로 여기로 올 수 있어서,
/// 뒤로 가기가 작가 페이지로 이어지지 않는다.
class WorkScreen extends ConsumerWidget {
  const WorkScreen({super.key, required this.contentId});

  final String contentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final page = ref.watch(workPageProvider(contentId));

    return Scaffold(
      appBar: AppBar(title: Text(page.value?.work.title ?? l10n.workTitle)),
      body: page.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        // 공개가 아닌 작품은 서버가 404로 답한다. 화면은 그것을 "없다"고도
        // "비공개다"라고도 말하지 않는다 — 둘을 가르는 순간 존재가 새어 나간다.
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(l10n.workLoadFailed),
              TextButton(
                onPressed: () => ref.invalidate(workPageProvider(contentId)),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
        data: (data) => _Body(page: data),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.page});

  final WorkPage page;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final work = page.work;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (work.thumbnailUrl != null)
          Image.network(
            work.thumbnailUrl!,
            height: 180,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        const SizedBox(height: 12),
        Text(work.title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        _Byline(work: work),
        ContentNotice(provenance: work.aiProvenance),
        if (work.synopsis.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(work.synopsis, style: theme.textTheme.bodyMedium),
        ],
        // 시대·배경은 작가가 안 적을 수 있다. 빈 제목만 남기지 않는다.
        if (page.era.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(l10n.era, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(page.era, style: theme.textTheme.bodyMedium),
        ],
        if (page.backgroundDescription.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(l10n.background, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(page.backgroundDescription, style: theme.textTheme.bodyMedium),
        ],
        // 작가가 작품 덧글을 켜 뒀을 때만 뜬다. 꺼져 있으면 이 자리에 아무것도 없다.
        CommentSection(
          target: workTarget(work.contentId),
          ownerUid: work.authorUid,
        ),
      ],
    );
  }
}

/// 작가 이름 · 2차 창작 여부(결정 22) · 평가 — 누르면 작가 페이지로. 목록과 같은
/// 평가 문장을 쓴다.
class _Byline extends StatelessWidget {
  const _Byline({required this.work});

  final CommunityWork work;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final text = Text(_line(work, l10n), style: theme.textTheme.bodySmall);
    if (work.authorUid.isEmpty) return text;

    return InkWell(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => AuthorScreen(authorUid: work.authorUid),
      )),
      child: text,
    );
  }
}

String _line(CommunityWork work, AppLocalizations l10n) {
  final parts = <String>[];
  if (work.authorNickname.isNotEmpty) parts.add(work.authorNickname);
  if (work.isFanWork) parts.add(l10n.derivative);
  parts.add(work.ratingLabel);
  return parts.join(' · ');
}
