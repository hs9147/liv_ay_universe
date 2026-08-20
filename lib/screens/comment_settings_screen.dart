import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/comments.dart';
import '../services/public_games.dart' show universeApiProvider;

/// 덧글 설정 — **내 페이지를 여는 자리.**
///
/// 두 표면을 따로 켠다. 하나로 묶으면 "작가 페이지는 열되 작품마다 달리는 말은 받고
/// 싶지 않다"는 선택이 사라진다.
///
/// 끄면 이미 달린 덧글은 **지워지지 않고 안 보이게 된다.** 다시 켜면 그대로 돌아온다 —
/// 끄는 것과 지우는 것은 다른 동작이고, 여기서 그 말을 해 준다. 지우려면 각 덧글을
/// 지운다(그 권한은 표면 주인에게 있다).
class CommentSettingsScreen extends ConsumerStatefulWidget {
  const CommentSettingsScreen({super.key});

  @override
  ConsumerState<CommentSettingsScreen> createState() => _CommentSettingsScreenState();
}

class _CommentSettingsScreenState extends ConsumerState<CommentSettingsScreen> {
  bool _saving = false;

  Future<void> _save(CommentSettings next) async {
    setState(() => _saving = true);
    try {
      await saveCommentSettings(ref.read(universeApiProvider), next);
      ref.invalidate(commentSettingsProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(commentFailureMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(commentSettingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('덧글 설정')),
      body: settings.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('설정을 불러오지 못했습니다.'),
              TextButton(
                onPressed: () => ref.invalidate(commentSettingsProvider),
                child: const Text('다시 시도'),
              ),
            ],
          ),
        ),
        data: (current) => ListView(
          children: [
            SwitchListTile(
              value: current.authorPage,
              onChanged: _saving
                  ? null
                  : (v) => _save(CommentSettings(
                      authorPage: v, workPages: current.workPages)),
              title: const Text('작가 페이지에 덧글 받기'),
            ),
            SwitchListTile(
              value: current.workPages,
              onChanged: _saving
                  ? null
                  : (v) => _save(CommentSettings(
                      authorPage: current.authorPage, workPages: v)),
              title: const Text('작품 페이지에 덧글 받기'),
              subtitle: const Text('내 작품 전체에 적용됩니다.'),
            ),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                '끄면 이미 달린 덧글은 보이지 않게 될 뿐 지워지지 않습니다. 다시 켜면 그대로 돌아옵니다.\n'
                '덧글은 쓴 사람과 내가 지울 수 있습니다.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
