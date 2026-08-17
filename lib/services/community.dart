import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'public_games.dart' show universeApiProvider;

/// community 작품 한 건 — 서버가 주는 **열람 투영**이다.
///
/// 게임 시작용 페이로드(설정문·등장인물·사건)는 여기 오지 않는다. 서버가 아예 다른
/// 문서(`contents_public`)를 읽기 때문이고, 그래서 이 모델에 그 필드를 담을 자리도 없다.
class CommunityWork {
  const CommunityWork({
    required this.contentId,
    required this.title,
    this.synopsis = '',
    this.thumbnailUrl,
    this.authorNickname = '',
    this.avgRating = 0,
    this.ratingCount = 0,
    this.origin,
  });

  final String contentId;
  final String title;
  final String synopsis;
  final String? thumbnailUrl;
  final String authorNickname;
  final double avgRating;
  final int ratingCount;

  /// 결정 22 — 공식/2차 창작 출처. 지금은 발행 경로가 채우지 않아 대개 null이고,
  /// 그건 "출처 미상"이 아니라 **원작자 공식이 기본**이라는 뜻이다.
  final Map<String, dynamic>? origin;

  bool get isFanWork => origin?['kind'] == 'fan';

  factory CommunityWork.fromJson(Map<String, dynamic> json) => CommunityWork(
        contentId: json['content_id'] as String,
        // 제목이 비어도 목록에서 사라지는 것보다 id라도 보이는 편이 낫다.
        title: (json['title'] as String?)?.trim().isNotEmpty == true
            ? json['title'] as String
            : json['content_id'] as String,
        synopsis: (json['synopsis'] as String?) ?? '',
        thumbnailUrl: json['thumbnail_url'] as String?,
        authorNickname: (json['author_nickname'] as String?) ?? '',
        avgRating: (json['avg_rating'] as num?)?.toDouble() ?? 0,
        ratingCount: (json['rating_count'] as num?)?.toInt() ?? 0,
        origin: json['origin'] as Map<String, dynamic>?,
      );
}

/// 작가 페이지. 작품이 없어도 오류가 아니다 — 발행을 내린 작가와 없는 작가를
/// 구분할 수 없으므로 빈 페이지가 둘 다에 맞는 답이다.
class AuthorPage {
  const AuthorPage({
    required this.authorUid,
    this.nickname = '',
    this.works = const [],
  });

  final String authorUid;
  final String nickname;
  final List<CommunityWork> works;

  bool get isEmpty => works.isEmpty;

  factory AuthorPage.fromJson(Map<String, dynamic> json) => AuthorPage(
        authorUid: json['author_uid'] as String,
        nickname: (json['nickname'] as String?) ?? '',
        works: ((json['works'] as List<dynamic>?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(CommunityWork.fromJson)
            .toList(growable: false),
      );
}

final authorPageProvider =
    FutureProvider.family<AuthorPage, String>((ref, authorUid) async {
  final res = await ref
      .read(universeApiProvider)
      .getJson('/api/v1/community/authors/$authorUid');
  return AuthorPage.fromJson(res);
});
