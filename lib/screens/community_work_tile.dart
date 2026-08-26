import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/community.dart';
import 'content_notice.dart';
import 'work_screen.dart';

/// 작품 한 줄 — 작가 페이지와 커뮤니티 목록이 같은 것을 그린다.
///
/// 두 자리에서 각자 만들면 표시 문구·정렬이 조용히 갈린다. 원래 `AuthorScreen`
/// 안에만 있던 것을 여기로 뽑았다 — 커뮤니티 탭 랜딩이 같은 것을 그려야 하기 때문이다.
class CommunityWorkTile extends StatelessWidget {
  const CommunityWorkTile({super.key, required this.work, this.trailing});

  final CommunityWork work;

  /// 줄 오른쪽에 붙일 것. Games▸VN 탭이 여기에 플레이 버튼을 단다 — 커뮤니티
  /// 목록은 읽는 자리라 비워 둔다. 줄을 누르는 것은 **양쪽 다** 작품 페이지로
  /// 간다: 무엇인지 보고 나서 시작하는 순서를 지운 적이 없다.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
        leading: work.thumbnailUrl == null
            ? const Icon(Icons.menu_book_outlined)
            : Image.network(
                work.thumbnailUrl!,
                width: 40,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(Icons.menu_book_outlined),
              ),
        title: Text(work.title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_line(work, l10n)),
            ContentNotice(provenance: work.aiProvenance, dense: true),
          ],
        ),
        trailing: trailing,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => WorkScreen(contentId: work.contentId),
        )),
    );
  }
}

/// 2차 창작은 출처를 명시한다 (결정 22). 평가 문장은 작품 페이지와 같은 것을 쓴다.
String _line(CommunityWork work, AppLocalizations l10n) {
  final parts = <String>[];
  if (work.isFanWork) parts.add(l10n.derivative);
  parts.add(work.ratingLabel);
  if (work.synopsis.isNotEmpty) parts.add(work.synopsis);
  return parts.join(' · ');
}
