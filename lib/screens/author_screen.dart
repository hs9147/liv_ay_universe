import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/comments.dart';
import '../services/community.dart';
import 'comment_section.dart';
import 'work_screen.dart';

/// 작가 페이지 — 그 작가가 공개한 작품들 (결정 21).
///
/// 지금 여기 닿는 길은 games 목록에서 만든 사람을 누르는 것 하나뿐이다. community 탭의
/// 랜딩 목록은 아직 없다 — 그걸 만들려면 "발행된 작품 목록"의 두 번째 구현이 되거나
/// (결정 32가 막는다) 출시 임박한 app-api의 `/content/list`를 갈라야 해서, 지금 고를
/// 자리가 아니다.
class AuthorScreen extends ConsumerWidget {
  const AuthorScreen({super.key, required this.authorUid});

  final String authorUid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(authorPageProvider(authorUid));

    return Scaffold(
      appBar: AppBar(title: Text(page.value?.nickname ?? '작가')),
      body: page.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('작가 페이지를 불러오지 못했습니다.'),
              TextButton(
                onPressed: () => ref.invalidate(authorPageProvider(authorUid)),
                child: const Text('다시 시도'),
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
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: Text('공개된 작품이 없습니다.')),
                ),
              for (final work in data.works) _workTile(context, work),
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

  Widget _workTile(BuildContext context, CommunityWork work) => ListTile(
        leading: work.thumbnailUrl == null
            ? const Icon(Icons.menu_book_outlined)
            : Image.network(
                work.thumbnailUrl!,
                width: 40,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(Icons.menu_book_outlined),
              ),
        title: Text(work.title),
        subtitle: Text(_workLine(work)),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => WorkScreen(contentId: work.contentId),
        )),
      );
}

/// 2차 창작은 출처를 명시한다 (결정 22). 평가 문장은 작품 페이지와 같은 것을 쓴다.
String _workLine(CommunityWork work) {
  final parts = <String>[];
  if (work.isFanWork) parts.add('2차 창작');
  parts.add(work.ratingLabel);
  if (work.synopsis.isNotEmpty) parts.add(work.synopsis);
  return parts.join(' · ');
}
