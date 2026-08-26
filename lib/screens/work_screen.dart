import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../services/comments.dart';
import '../services/community.dart';
import '../services/vn_link.dart';
import 'content_notice.dart';
import 'author_screen.dart';
import 'comment_section.dart';

/// 작품 페이지 — 읽는 사람이 보는 면 (결정 21).
///
/// **읽기 시작하는 자리가 됐다 (2026-08-27 정정).** 전에는 여기에 버튼을 두지
/// 않았고, 이유는 "이 앱에 없는 런타임을 약속하게 된다"였다. 그 전제가 딥링크로
/// 사라진다 — 버튼이 약속하는 것은 이 앱의 런타임이 아니라 **그것을 가진 앱으로
/// 넘겨준다는 것**이고, 넘겨줄 길은 frontend와 백엔드에 이미 깔려 있었다
/// (`livay://play/<contentId>`, `<app-api>/play/<contentId>`). [openVn] 참조.
///
/// VN 본편은 여전히 frontend 앱이 연다. universe가 갖는 것은 열람 표면과 **길**뿐이다.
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
        const SizedBox(height: 16),
        // 시놉시스보다 위에 둔다. 읽고 나서 시작하는 사람과 바로 시작하는 사람이
        // 둘 다 있고, 뒤에 두면 후자가 스크롤을 해야 한다.
        FilledButton.icon(
          onPressed: () => _play(context, work.contentId),
          icon: const Icon(Icons.play_arrow),
          label: Text(l10n.vnPlay),
        ),
        const SizedBox(height: 4),
        // 다른 앱이 뜬다는 것을 누르기 전에 말한다.
        Text(
          l10n.vnLivesInMainApp,
          style: theme.textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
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

/// 앱이 없어 못 열린 것은 고장이 아니다 — 사유를 한 줄로 말하고 끝낸다.
Future<void> _play(BuildContext context, String contentId) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  if (await openVn(contentId)) return;
  messenger.showSnackBar(SnackBar(content: Text(l10n.vnOpenFailed)));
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
