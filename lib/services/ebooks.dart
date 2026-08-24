import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ai_provenance.dart';
import 'api_client.dart';
import 'public_games.dart' show universeApiProvider;

/// 전자책 — studio 산출물이 universe로 이어지는 첫 콘텐츠 축(총괄 확정 2026-08).
///
/// VN(`CommunityWork`)과 두 가지가 갈린다: **평가 점수가 없다**(발행이 곧 등록이라
/// 잴 것이 없다), **공개 전환이 여기(universe)에 있다**(VN은 frontend에 있다 — 결정
/// 28을 읽는 앱 기준으로 옮긴 것). 그래서 모델도 따로 둔다 — `CommunityWork`에
/// `avg_rating`을 억지로 끼워 넣으면 없는 값을 있는 척하게 된다.

class Ebook {
  const Ebook({
    required this.contentId,
    required this.title,
    this.synopsis = '',
    this.thumbnailUrl,
    this.authorUid = '',
    this.authorNickname = '',
    this.chapterCount = 0,
    this.aiProvenance = const AiProvenance(),
  });

  final String contentId;
  final String title;
  final String synopsis;
  final String? thumbnailUrl;
  final String authorUid;
  final String authorNickname;
  final int chapterCount;

  /// 생성형 AI 표시의 근거. 근거가 없으면 라벨을 안 붙인다.
  final AiProvenance aiProvenance;

  factory Ebook.fromJson(Map<String, dynamic> json) => Ebook(
        contentId: json['content_id'] as String,
        title: (json['title'] as String?)?.trim().isNotEmpty == true
            ? json['title'] as String
            : json['content_id'] as String,
        synopsis: (json['synopsis'] as String?) ?? '',
        thumbnailUrl: json['thumbnail_url'] as String?,
        authorUid: (json['author_uid'] as String?) ?? '',
        authorNickname: (json['author_nickname'] as String?) ?? '',
        chapterCount: (json['chapter_count'] as num?)?.toInt() ?? 0,
        aiProvenance: AiProvenance.fromJson(
            json['ai_provenance'] as Map<String, dynamic>?),
      );
}

class EbookChapter {
  const EbookChapter({this.title = '', this.text = ''});

  final String title;
  final String text;

  factory EbookChapter.fromJson(Map<String, dynamic> json) => EbookChapter(
        title: (json['title'] as String?) ?? '',
        text: (json['text'] as String?) ?? '',
      );
}

class EbookPage {
  const EbookPage({required this.book, this.chapters = const []});

  final Ebook book;
  final List<EbookChapter> chapters;

  factory EbookPage.fromJson(Map<String, dynamic> json) => EbookPage(
        book: Ebook.fromJson(json),
        chapters: ((json['chapters'] as List<dynamic>?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(EbookChapter.fromJson)
            .toList(growable: false),
      );
}

/// 내 서재 항목 — 공개 여부를 스위치로 켜는 자리라 그 값을 들고 다닌다.
class MyBook {
  const MyBook({required this.book, this.isPublic = false});

  final Ebook book;
  final bool isPublic;

  factory MyBook.fromJson(Map<String, dynamic> json) =>
      MyBook(book: Ebook.fromJson(json), isPublic: json['is_public'] == true);
}

final browseEbooksProvider = FutureProvider<List<Ebook>>((ref) async {
  final rows = await ref.read(universeApiProvider).getList('/api/v1/ebooks');
  return rows.cast<Map<String, dynamic>>().map(Ebook.fromJson).toList(growable: false);
});

/// 비공개 책은 서버가 404로 답한다 — 존재를 확인시켜 주지 않는다(작품 페이지와 같은 판단).
final ebookProvider = FutureProvider.family<EbookPage, String>((ref, contentId) async {
  final res = await ref.read(universeApiProvider).getJson('/api/v1/ebooks/$contentId');
  return EbookPage.fromJson(res);
});

final myBooksProvider = FutureProvider<List<MyBook>>((ref) async {
  final rows = await ref.read(universeApiProvider).getList('/api/v1/ebooks/me');
  return rows.cast<Map<String, dynamic>>().map(MyBook.fromJson).toList(growable: false);
});

Future<void> setEbookVisibility(ApiClient api, String contentId, bool isPublic) =>
    api.patchJson('/api/v1/ebooks/$contentId/visibility', {'is_public': isPublic});
