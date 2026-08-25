import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../services/auth.dart';
import '../services/comments.dart';
import '../services/public_games.dart' show universeApiProvider;
import 'sign_in_screen.dart';

/// 덧글 — 작가 페이지와 작품 페이지가 같이 쓴다.
///
/// **작가가 닫아 둔 표면에는 아무것도 그리지 않는다.** 빈 목록이나 "덧글이 없습니다"를
/// 그리면 닫아 둔 것이 열려 있는데 비어 있는 것처럼 보인다. 서버가 `enabled`로 둘을
/// 나눠 답하는 이유가 그것이다.
///
/// 지울 수 있는 사람은 **쓴 사람과 그 표면의 주인**이고, 그 판정은 서버가 다시 한다.
/// 여기서 버튼을 그릴지 정하는 것은 화면 편의일 뿐이라 `ownerUid`를 받아서 본다 —
/// 작가 페이지면 그 작가, 작품 페이지면 작품의 작가다.
class CommentSection extends ConsumerStatefulWidget {
  const CommentSection({super.key, required this.target, required this.ownerUid});

  final CommentTarget target;
  final String ownerUid;

  @override
  ConsumerState<CommentSection> createState() => _CommentSectionState();
}

class _CommentSectionState extends ConsumerState<CommentSection> {
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<bool> _ensureSignedIn() async {
    if (ref.read(authUserProvider).value != null) return true;
    final signedIn = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const SignInScreen()));
    return signedIn == true;
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _send() async {
    final body = _controller.text.trim();
    if (body.isEmpty) return;
    if (!await _ensureSignedIn()) return;

    setState(() => _sending = true);
    try {
      await postComment(ref.read(universeApiProvider), widget.target, body);
      _controller.clear();
      ref.invalidate(commentsProvider(widget.target));
    } catch (e) {
      if (mounted) _say(commentFailureMessage(context, e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _delete(Comment comment) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(l10n.deleteCommentConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.cancel)),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(l10n.delete)),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await deleteComment(ref.read(universeApiProvider), comment.commentId);
      ref.invalidate(commentsProvider(widget.target));
    } catch (e) {
      if (mounted) _say(commentFailureMessage(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final thread = ref.watch(commentsProvider(widget.target));
    final theme = Theme.of(context);
    final me = ref.watch(authUserProvider).value?.uid;

    return thread.when(
      // 불러오는 중·못 불러온 것은 조용히 지나간다. 덧글은 페이지의 곁가지이고,
      // 이것 때문에 작품 페이지가 오류 화면이 되면 안 된다.
      loading: () => const SizedBox.shrink(),
      error: (e, _) => const SizedBox.shrink(),
      data: (data) {
        if (!data.enabled) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
            Text(l10n.comments, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            if (data.comments.isEmpty)
              Text(l10n.noComments, style: theme.textTheme.bodySmall),
            for (final comment in data.comments)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(comment.displayName, style: theme.textTheme.bodySmall),
                subtitle: Text(comment.body, style: theme.textTheme.bodyMedium),
                trailing: (me != null && (me == comment.authorUid || me == widget.ownerUid))
                    ? IconButton(
                        onPressed: () => _delete(comment),
                        tooltip: l10n.delete,
                        icon: const Icon(Icons.delete_outline),
                      )
                    : null,
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    maxLength: 1000,
                    minLines: 1,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: l10n.writeComment,
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _sending ? null : _send,
                  child: Text(_sending ? l10n.sending : l10n.send),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
