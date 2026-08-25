import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ai_provenance.dart';
import 'comics.dart';
import 'ebooks.dart';
import 'public_games.dart' show universeApiProvider;
import 'reels.dart';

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
    this.authorUid = '',
    this.authorNickname = '',
    this.avgRating = 0,
    this.ratingCount = 0,
    this.origin,
    this.aiProvenance = const AiProvenance(),
  });

  final String contentId;
  final String title;
  final String synopsis;
  final String? thumbnailUrl;
  final String authorUid;
  final String authorNickname;
  final double avgRating;
  final int ratingCount;

  /// 결정 22 — 공식/2차 창작 출처. 지금은 발행 경로가 채우지 않아 대개 null이고,
  /// 그건 "출처 미상"이 아니라 **원작자 공식이 기본**이라는 뜻이다.
  final Map<String, dynamic>? origin;

  /// 생성형 AI 표시의 근거. 근거가 없으면 라벨을 안 붙인다.
  final AiProvenance aiProvenance;

  bool get isFanWork => origin?['kind'] == 'fan';

  /// 평가가 없는 작품을 0점으로 그리지 않는다 — 새 작품이 최악점으로 뜨는 것을 막는다.
  /// 목록과 작품 페이지가 같은 문장을 쓰도록 여기 한 벌만 둔다.
  String get ratingLabel =>
      ratingCount == 0 ? '평가 없음' : '★ $avgRating (${ratingCount}명)';

  factory CommunityWork.fromJson(Map<String, dynamic> json) => CommunityWork(
        contentId: json['content_id'] as String,
        // 제목이 비어도 목록에서 사라지는 것보다 id라도 보이는 편이 낫다.
        title: (json['title'] as String?)?.trim().isNotEmpty == true
            ? json['title'] as String
            : json['content_id'] as String,
        synopsis: (json['synopsis'] as String?) ?? '',
        thumbnailUrl: json['thumbnail_url'] as String?,
        authorUid: (json['author_uid'] as String?) ?? '',
        authorNickname: (json['author_nickname'] as String?) ?? '',
        avgRating: (json['avg_rating'] as num?)?.toDouble() ?? 0,
        ratingCount: (json['rating_count'] as num?)?.toInt() ?? 0,
        origin: json['origin'] as Map<String, dynamic>?,
        aiProvenance: AiProvenance.fromJson(
            json['ai_provenance'] as Map<String, dynamic>?),
      );
}

/// 작가 페이지. 작품이 없어도 오류가 아니다 — 발행을 내린 작가와 없는 작가를
/// 구분할 수 없으므로 빈 페이지가 둘 다에 맞는 답이다.
/// 작가가 낸 것 — **네 축 전부**(총괄 확정 2026-08).
///
/// 전에는 VN만 들고 있었다. 작가가 전자책·웹툰·쇼츠를 공개해도 자기 페이지에는
/// 안 나왔다 — 페이지는 멀쩡히 뜨고 목록만 짧았다.
///
/// 축을 합치지 않고 나눠 든다. 화면이 축마다 다르게 열기 때문이다 — 전자책은
/// 읽기, 웹툰은 이어보기, 쇼츠는 재생. 합쳐 두면 눌러 봐야 무엇인지 알게 된다.
class AuthorPage {
  const AuthorPage({
    required this.authorUid,
    this.nickname = '',
    this.works = const [],
    this.ebooks = const [],
    this.comics = const [],
    this.reels = const [],
  });

  final String authorUid;
  final String nickname;
  final List<CommunityWork> works;
  final List<Ebook> ebooks;
  final List<Comic> comics;
  final List<Reel> reels;

  bool get isEmpty =>
      works.isEmpty && ebooks.isEmpty && comics.isEmpty && reels.isEmpty;

  static List<T> _list<T>(
          Map<String, dynamic> json, String key, T Function(Map<String, dynamic>) of) =>
      ((json[key] as List<dynamic>?) ?? const [])
          .cast<Map<String, dynamic>>()
          .map(of)
          .toList(growable: false);

  factory AuthorPage.fromJson(Map<String, dynamic> json) => AuthorPage(
        authorUid: json['author_uid'] as String,
        nickname: (json['nickname'] as String?) ?? '',
        works: _list(json, 'works', CommunityWork.fromJson),
        ebooks: _list(json, 'ebooks', Ebook.fromJson),
        comics: _list(json, 'comics', Comic.fromJson),
        reels: _list(json, 'reels', Reel.fromJson),
      );
}

/// 커뮤니티 탭 랜딩 — 작가 지정 없이 공개된 작품 최신순. 서버가 `author_page`와
/// 같은 판정(`is_browsable`)을 쓰므로, 여기 없는 것은 작가 페이지에도 없다.
final browseWorksProvider = FutureProvider<List<CommunityWork>>((ref) async {
  final rows =
      await ref.read(universeApiProvider).getList('/api/v1/community/works');
  return rows
      .cast<Map<String, dynamic>>()
      .map(CommunityWork.fromJson)
      .toList(growable: false);
});

final authorPageProvider =
    FutureProvider.family<AuthorPage, String>((ref, authorUid) async {
  final res = await ref
      .read(universeApiProvider)
      .getJson('/api/v1/community/authors/$authorUid');
  return AuthorPage.fromJson(res);
});

/// 작품 페이지. 서버가 주는 것은 **작가 페이지의 목록 항목과 같은 투영에 시대·배경이
/// 더 붙은 것**이라, 겹치는 부분은 `CommunityWork.fromJson`이 그대로 읽는다 —
/// 같은 키를 두 번 해석하면 그게 결정 32가 막는 상태의 클라이언트판이다.
///
/// 게임 페이로드는 여기에도 없다. 서버가 `contents_public`만 읽으므로 담을 것이
/// 오지 않는다.
class WorkPage {
  const WorkPage({
    required this.work,
    this.era = '',
    this.backgroundDescription = '',
  });

  final CommunityWork work;
  final String era;
  final String backgroundDescription;

  factory WorkPage.fromJson(Map<String, dynamic> json) => WorkPage(
        work: CommunityWork.fromJson(json),
        era: (json['era'] as String?) ?? '',
        backgroundDescription: (json['background_description'] as String?) ?? '',
      );
}

/// 공개되지 않은 작품은 서버가 404로 답한다 — 존재를 확인시켜 주지 않는다. 화면은
/// 그 404를 "불러오지 못했습니다"로 받고, 그 이상 캐묻지 않는다.
final workPageProvider =
    FutureProvider.family<WorkPage, String>((ref, contentId) async {
  final res = await ref
      .read(universeApiProvider)
      .getJson('/api/v1/community/works/$contentId');
  return WorkPage.fromJson(res);
});
