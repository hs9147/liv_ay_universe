import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ai_provenance.dart';
import 'api_client.dart';
import 'public_games.dart' show universeApiProvider;

/// 웹툰 — 전자책과 나란히 books 탭에 선다.
///
/// 규칙은 전자책과 같다: 평가 점수가 없고(발행이 곧 등록), 공개 전환이 여기에 있다.
/// 다른 것은 본문이 텍스트가 아니라 **페이지 이미지**라는 것뿐이라, 모델도 그
/// 차이만큼만 다르다 — 표지는 따로 없고 첫 장이 표지다.

class Comic {
  const Comic({
    required this.contentId,
    required this.title,
    this.synopsis = '',
    this.thumbnailUrl,
    this.authorUid = '',
    this.authorNickname = '',
    this.layout = '',
    this.pageCount = 0,
    this.aiProvenance = const AiProvenance(),
  });

  final String contentId;
  final String title;
  final String synopsis;

  /// 첫 장. 웹툰에 따로 표지를 만들게 하지 않는다.
  final String? thumbnailUrl;
  final String authorUid;
  final String authorNickname;

  /// `webtoon`(세로 이어보기) 또는 `comics`(장 넘김). 읽기 방식을 가른다.
  final String layout;
  final int pageCount;
  final AiProvenance aiProvenance;

  factory Comic.fromJson(Map<String, dynamic> json) => Comic(
        contentId: json['content_id'] as String,
        title: (json['title'] as String?)?.trim().isNotEmpty == true
            ? json['title'] as String
            : json['content_id'] as String,
        synopsis: (json['synopsis'] as String?) ?? '',
        thumbnailUrl: json['thumbnail_url'] as String?,
        authorUid: (json['author_uid'] as String?) ?? '',
        authorNickname: (json['author_nickname'] as String?) ?? '',
        layout: (json['layout'] as String?) ?? '',
        pageCount: (json['page_count'] as num?)?.toInt() ?? 0,
        aiProvenance: AiProvenance.fromJson(
            json['ai_provenance'] as Map<String, dynamic>?),
      );
}

class ComicPage {
  const ComicPage({required this.comic, this.pages = const []});

  final Comic comic;
  final List<String> pages;

  factory ComicPage.fromJson(Map<String, dynamic> json) => ComicPage(
        comic: Comic.fromJson(json),
        pages: ((json['pages'] as List<dynamic>?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map((p) => (p['url'] as String?) ?? '')
            .where((u) => u.isNotEmpty)
            .toList(growable: false),
      );
}

/// 내 목록 항목 — 공개 스위치를 켜는 자리라 그 값을 들고 다닌다.
class MyComic {
  const MyComic({required this.comic, this.isPublic = false});

  final Comic comic;
  final bool isPublic;

  factory MyComic.fromJson(Map<String, dynamic> json) =>
      MyComic(comic: Comic.fromJson(json), isPublic: json['is_public'] == true);
}

final browseComicsProvider = FutureProvider<List<Comic>>((ref) async {
  final rows = await ref.read(universeApiProvider).getList('/api/v1/comics');
  return rows.cast<Map<String, dynamic>>().map(Comic.fromJson).toList(growable: false);
});

/// 비공개 웹툰은 서버가 404로 답한다 — 존재를 확인시켜 주지 않는다.
final comicProvider = FutureProvider.family<ComicPage, String>((ref, contentId) async {
  final res = await ref.read(universeApiProvider).getJson('/api/v1/comics/$contentId');
  return ComicPage.fromJson(res);
});

final myComicsProvider = FutureProvider<List<MyComic>>((ref) async {
  final rows = await ref.read(universeApiProvider).getList('/api/v1/comics/me');
  return rows.cast<Map<String, dynamic>>().map(MyComic.fromJson).toList(growable: false);
});

Future<void> setComicVisibility(ApiClient api, String contentId, bool isPublic) =>
    api.patchJson('/api/v1/comics/$contentId/visibility', {'is_public': isPublic});
