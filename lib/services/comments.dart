import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';
import 'public_games.dart' show universeApiProvider;

/// 덧글 — **작가가 켠 표면에서만** (총괄 확정 2026-08).
///
/// 표면은 둘이다: 작가 페이지와 작품 페이지. 작가가 각각 따로 켠다.
///
/// 서버가 "꺼짐"과 "아무도 안 씀"을 **다르게** 답한다(`enabled`). 화면이 그 둘을 같은
/// 빈 목록으로 그리면 작가가 닫아 둔 사실이 사라지므로, 여기 모델도 둘을 나눠 든다.
///
/// 읽기는 로그인 없이 된다. 쓰기·지우기는 로그인이고, 그 판정은 서버가 한다 — 화면은
/// 토큰이 있는지만 보고 로그인 화면으로 보낸다(평가와 같은 태도).

/// 어느 표면인가. 레코드라 값이 같으면 같은 것으로 취급된다 — provider family 키로
/// 그대로 쓸 수 있다.
typedef CommentTarget = ({String type, String id});

CommentTarget authorTarget(String authorUid) => (type: 'author', id: authorUid);
CommentTarget workTarget(String contentId) => (type: 'work', id: contentId);

String _basePath(CommentTarget target) => target.type == 'author'
    ? '/api/v1/community/authors/${target.id}/comments'
    : '/api/v1/community/works/${target.id}/comments';

class Comment {
  const Comment({
    required this.commentId,
    required this.authorUid,
    this.authorNickname = '',
    this.body = '',
    this.createdAt = '',
  });

  final String commentId;
  final String authorUid;
  final String authorNickname;
  final String body;
  final String createdAt;

  /// 닉네임을 안 정한 사람이 있다. 빈 줄을 두면 누가 썼는지 없는 것처럼 보인다.
  String get displayName => authorNickname.isNotEmpty ? authorNickname : '이름 없음';

  factory Comment.fromJson(Map<String, dynamic> json) => Comment(
        commentId: json['comment_id'] as String,
        authorUid: (json['author_uid'] as String?) ?? '',
        authorNickname: (json['author_nickname'] as String?) ?? '',
        body: (json['body'] as String?) ?? '',
        createdAt: (json['created_at'] as String?) ?? '',
      );
}

/// 한 표면의 덧글. **꺼진 것과 빈 것은 다르다.**
class CommentThread {
  const CommentThread({required this.enabled, this.comments = const []});

  final bool enabled;
  final List<Comment> comments;

  factory CommentThread.fromJson(Map<String, dynamic> json) => CommentThread(
        // 서버가 값을 안 주면 꺼진 것으로 본다 — 안전 기본값은 서버와 같은 방향이다.
        enabled: json['enabled'] == true,
        comments: ((json['comments'] as List<dynamic>?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(Comment.fromJson)
            .toList(growable: false),
      );
}

final commentsProvider =
    FutureProvider.family<CommentThread, CommentTarget>((ref, target) async {
  final res = await ref.read(universeApiProvider).getJson(_basePath(target));
  return CommentThread.fromJson(res);
});

Future<Comment> postComment(ApiClient api, CommentTarget target, String body) async {
  final res = await api.postJson(_basePath(target), {'body': body});
  return Comment.fromJson(res);
}

Future<void> deleteComment(ApiClient api, String commentId) =>
    api.delete('/api/v1/community/comments/$commentId');

/// 내가 어느 표면을 열어 뒀는가. 둘 다 기본은 꺼짐이다.
class CommentSettings {
  const CommentSettings({this.authorPage = false, this.workPages = false});

  final bool authorPage;
  final bool workPages;

  factory CommentSettings.fromJson(Map<String, dynamic> json) => CommentSettings(
        authorPage: json['author_page'] == true,
        workPages: json['work_pages'] == true,
      );

  Map<String, dynamic> toJson() =>
      {'author_page': authorPage, 'work_pages': workPages};
}

final commentSettingsProvider = FutureProvider<CommentSettings>((ref) async {
  final res = await ref
      .read(universeApiProvider)
      .getJson('/api/v1/community/me/comment-settings');
  return CommentSettings.fromJson(res);
});

Future<CommentSettings> saveCommentSettings(
    ApiClient api, CommentSettings settings) async {
  final res = await api.putJson(
      '/api/v1/community/me/comment-settings', settings.toJson());
  return CommentSettings.fromJson(res);
}

/// 왜 못 썼는지. 서버가 코드로 답하고, 화면은 그걸 사람 말로 옮긴다.
///
/// 401·422는 "로그인했는데도" 나올 수 있다 — 토큰이 만료됐거나 다른 기기에서
/// 로그아웃된 것이다. 평가 화면과 같은 판단이라 문구도 같게 둔다.
String commentFailureMessage(Object error) {
  if (error is DioException) {
    final status = error.response?.statusCode;
    final data = error.response?.data;
    final detail = data is Map ? data['detail'] : null;
    final code = detail is Map ? detail['code'] : null;
    if (code == 'COMMENTS_DISABLED') return '작가가 덧글을 받지 않습니다.';
    if (code == 'COMMENT_TOO_LONG') return '덧글이 너무 깁니다.';
    if (status == 401 || status == 422) {
      return '로그인이 만료되었습니다. 다시 로그인해 주세요.';
    }
    if (status == 404) return '이미 사라진 글입니다.';
  }
  return '덧글을 보내지 못했습니다.';
}
