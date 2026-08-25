import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ai_provenance.dart';
import 'api_client.dart';
import 'public_games.dart' show universeApiProvider;

/// 쇼츠 — 전자책·웹툰과 같은 규칙, 본문이 영상 하나라는 것만 다르다.
///
/// **길이와 비율은 작가가 신고한 값이다.** 서버가 파일을 디코딩하지 않아 확인할 수
/// 없다(업로드 스키마 v1 §4). 필드 이름이 그것을 밝히고 있으므로 화면에서도 잰 값처럼
/// 쓰지 않는다 — 목록에서 어림잡는 데만 쓴다.

class Reel {
  const Reel({
    required this.contentId,
    required this.title,
    this.synopsis = '',
    this.thumbnailUrl,
    this.authorUid = '',
    this.authorNickname = '',
    this.videoUrl = '',
    this.videoType = '',
    this.declaredDurationSeconds,
    this.aspect = '',
    this.aiProvenance = const AiProvenance(),
  });

  final String contentId;
  final String title;
  final String synopsis;
  final String? thumbnailUrl;
  final String authorUid;
  final String authorNickname;

  /// 재생 주소. 목록 투영에도 실려 온다.
  final String videoUrl;

  /// `video/mp4` 또는 `video/webm` — 브라우저가 구울 수 있는 것을 받기로 했다.
  final String videoType;

  /// **잰 값이 아니라 신고값이다.** 이름이 곧 경고다.
  final double? declaredDurationSeconds;
  final String aspect;
  final AiProvenance aiProvenance;

  factory Reel.fromJson(Map<String, dynamic> json) => Reel(
        contentId: json['content_id'] as String,
        title: (json['title'] as String?)?.trim().isNotEmpty == true
            ? json['title'] as String
            : json['content_id'] as String,
        synopsis: (json['synopsis'] as String?) ?? '',
        thumbnailUrl: json['thumbnail_url'] as String?,
        authorUid: (json['author_uid'] as String?) ?? '',
        authorNickname: (json['author_nickname'] as String?) ?? '',
        videoUrl: (json['video_url'] as String?) ?? '',
        videoType: (json['video_type'] as String?) ?? '',
        declaredDurationSeconds:
            (json['declared_duration_seconds'] as num?)?.toDouble(),
        aspect: (json['aspect'] as String?) ?? '',
        aiProvenance: AiProvenance.fromJson(
            json['ai_provenance'] as Map<String, dynamic>?),
      );
}

/// 내 목록 항목 — 공개 스위치를 켜는 자리라 그 값을 들고 다닌다.
class MyReel {
  const MyReel({required this.reel, this.isPublic = false});

  final Reel reel;
  final bool isPublic;

  factory MyReel.fromJson(Map<String, dynamic> json) =>
      MyReel(reel: Reel.fromJson(json), isPublic: json['is_public'] == true);
}

final browseReelsProvider = FutureProvider<List<Reel>>((ref) async {
  final rows = await ref.read(universeApiProvider).getList('/api/v1/reels');
  return rows.cast<Map<String, dynamic>>().map(Reel.fromJson).toList(growable: false);
});

/// 비공개 쇼츠는 서버가 404로 답한다 — 존재를 확인시켜 주지 않는다.
final reelProvider = FutureProvider.family<Reel, String>((ref, contentId) async {
  final res = await ref.read(universeApiProvider).getJson('/api/v1/reels/$contentId');
  return Reel.fromJson(res);
});

final myReelsProvider = FutureProvider<List<MyReel>>((ref) async {
  final rows = await ref.read(universeApiProvider).getList('/api/v1/reels/me');
  return rows.cast<Map<String, dynamic>>().map(MyReel.fromJson).toList(growable: false);
});

Future<void> setReelVisibility(ApiClient api, String contentId, bool isPublic) =>
    api.patchJson('/api/v1/reels/$contentId/visibility', {'is_public': isPublic});
