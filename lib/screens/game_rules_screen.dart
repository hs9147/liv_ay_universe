import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../services/api_client.dart';
import '../services/auth.dart';
import '../services/game_rules.dart';
import 'game_play_screen.dart';

/// 게임을 열기 전에 규칙을 읽는 자리.
///
/// 목록에서 곧바로 실행으로 가면, 판이 뜬 뒤에야 무슨 게임인지 알게 된다. 여기가
/// 그 사이에 선다 — 읽고 나서 실행을 누른다.
///
/// **문장은 서버가 만든 것을 그대로 그린다.** 여기서 프리미티브를 해석하기 시작하면
/// 같은 표가 세 곳(서버·Studio·앱)에 생긴다.
class GameRulesScreen extends ConsumerWidget {
  const GameRulesScreen({
    super.key,
    required this.gameId,
    required this.name,
    required this.embedded,
  });

  final String gameId;
  final String name;

  /// Unity 임베드가 이 빌드에 있는가. 없으면 실행 버튼을 내린다 — 규칙은 읽을 수
  /// 있어도 띄울 수는 없다.
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final rules = ref.watch(gameRulesProvider((gameId: gameId, locale: locale)));
    // **실행에는 계정이 필요하다.** 목록과 규칙은 누구나 보지만(boardgame_packages의
    // 그 둘은 인증이 없다), 정의를 받는 엔드포인트는 Authorization을 요구한다 —
    // 결정 33의 "브라우징은 비인증"이 거기까지는 아니다.
    //
    // 이걸 화면이 모르면 버튼이 눌리고 게임이 뜨다가 422로 죽는다. 실측에서 그랬다:
    // 판이 뜨기를 기다리다 "Couldn't open the game. fetch failed (422)"를 만난다.
    final signedIn = ref.watch(authUserProvider).value != null;

    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: rules.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 규칙을 못 받아도 게임은 띄울 수 있다 — 실패를 말하되 길은 막지 않는다.
                Text(
                  failureMessage(context, e, l10n.rulesLoadFailed),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => ref.invalidate(
                      gameRulesProvider((gameId: gameId, locale: locale))),
                  child: Text(l10n.retry),
                ),
              ],
            ),
          ),
        ),
        data: (book) => _Rules(book: book, l10n: l10n),
      ),
      // 못 누를 버튼을 그리지 않는다. 대신 왜 못 누르는지 그 자리에 적는다 —
      // 버튼이 사라진 이유를 알 수 없으면 그것도 고장으로 읽힌다.
      floatingActionButton: embedded && signedIn
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => GamePlayScreen(gameId: gameId, name: name),
              )),
              icon: const Icon(Icons.play_arrow),
              label: Text(l10n.play),
            )
          : null,
      bottomNavigationBar: embedded && !signedIn
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  l10n.gameSignInToPlay,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            )
          : null,
    );
  }
}

class _Rules extends StatelessWidget {
  const _Rules({required this.book, required this.l10n});

  final GameRules book;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (book.isEmpty) {
      return Center(child: Text(l10n.rulesEmpty));
    }

    return ListView(
      // 실행 버튼이 마지막 줄을 가리지 않도록 아래를 비워 둔다.
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Text(book.title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(l10n.rulesPlayers(book.players), style: theme.textTheme.bodySmall),
        const SizedBox(height: 16),
        for (final section in book.sections) ...[
          Text(section.title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          for (final line in section.lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('· '),
                  Expanded(
                    child: Text(
                      line.label.isEmpty ? line.text : '${line.label} — ${line.text}',
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}
