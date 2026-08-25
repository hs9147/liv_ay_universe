import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../services/auth.dart';
import '../services/game_host.dart';
import '../services/public_games.dart';
import 'author_screen.dart';
import 'game_play_screen.dart';
import 'sign_in_screen.dart';

/// 게임 (VN 제외 — VN은 frontend 앱). Studio에서 작가가 공개로 전환한 보드게임이
/// 여기 뜬다. 작업은 비공개가 기본이고, 발행만으로는 오지 않는다.
///
/// 실행은 Unity as a Library 네이티브 임베드가 받는다(결정 26) — [GameHost]가 그
/// 입구다. 임베드가 없는 빌드도 정상적으로 존재하므로, 그때는 실행 버튼을 내리고
/// 이유를 적는다. 눌러 놓고 30초 뒤에 실패하는 것보다 낫다.
class GamesScreen extends ConsumerWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final games = ref.watch(publicGamesProvider);
    final theme = Theme.of(context);
    // 아직 답이 오지 않았으면 없는 쪽으로 둔다. 없는데 있다고 그려서 누르게 하는 것이,
    // 있는데 잠깐 안 보이는 것보다 나쁘다.
    final embedded = ref.watch(gameHostAvailableProvider).value ?? false;

    return SafeArea(
      child: games.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _Notice(
          icon: Icons.cloud_off_outlined,
          text: l10n.listLoadFailed,
          action: TextButton(
            onPressed: () => ref.invalidate(publicGamesProvider),
            child: Text(l10n.retry),
          ),
        ),
        data: (list) {
          if (list.isEmpty) {
            return _Notice(
              icon: Icons.sports_esports_outlined,
              text: l10n.noGames,
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(publicGamesProvider),
            child: ListView.separated(
              itemCount: list.length + 1,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                if (i == list.length) {
                  // 임베드가 있으면 할 말이 없다 — 버튼이 이미 말하고 있다.
                  if (embedded) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      l10n.gameHostMissing,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  );
                }
                final game = list[i];
                return ListTile(
                  leading: const Icon(Icons.sports_esports_outlined),
                  title: Text(game.name),
                  subtitle: Text(_ratingLine(game, l10n)),
                  // 만든 사람을 눌러 작가 페이지로. community 탭에는 아직 랜딩 목록이
                  // 없어서, 지금 작가 페이지에 닿는 길은 여기뿐이다.
                  onTap: game.ownerUid.isEmpty
                      ? null
                      : () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => AuthorScreen(authorUid: game.ownerUid),
                          )),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        onPressed: () => _rate(context, ref, game),
                        child: Text(l10n.rate),
                      ),
                      if (embedded)
                        FilledButton(
                          onPressed: () => _play(context, ref, game),
                          child: Text(l10n.play),
                        ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

/// 세 상태를 각각 다르게 말한다. 안 매긴 게임을 0점으로 그리면 새 게임이 최악점으로
/// 뜨고, 공개 전 게임에 아무 말도 안 하면 매길 이유가 생기지 않는다.
String _ratingLine(PublicGame game, AppLocalizations l10n) {
  final r = game.rating;
  if (r.isEmpty) return l10n.ratingNone(game.version);
  if (!r.isPublic) {
    return l10n.ratingPending(game.version, r.count, r.remaining);
  }
  return l10n.ratingSummary(
      game.version, r.fun, r.function, r.difficulty, r.count);
}

/// 게임을 연다. 목록은 로그인 없이 읽히지만 패키지는 아니다 — Unity가 그 토큰으로
/// 직접 받아 오므로, 없는 채로 보내면 서버가 401로 끊는다(F2에서 사유가 그대로
/// 올라오는 것은 확인됐다). 여기서 먼저 로그인을 받는 이유는 그 왕복을 아끼려는 것이지,
/// 누가 열 수 있는지를 대신 판정하려는 것이 아니다 — 그건 여전히 서버가 정한다.
Future<void> _play(BuildContext context, WidgetRef ref, PublicGame game) async {
  if (ref.read(authUserProvider).value == null) {
    final signedIn = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const SignInScreen()));
    if (signedIn != true || !context.mounted) return;
  }
  await Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => GamePlayScreen(gameId: game.gameId, name: game.name),
  ));
}

Future<void> _rate(BuildContext context, WidgetRef ref, PublicGame game) async {
  // 목록은 로그인 없이 읽히지만 평가는 아니다 — 신원이 규칙의 일부다(결정 29·30).
  // 점수를 다 매기게 한 뒤에 거절하지 않도록 여기서 먼저 보낸다. 서버 규칙을 흉내 내는
  // 것이 아니라 **토큰이 있는지**를 보는 것이고, 누가 매길 수 있는지는 여전히 서버가
  // 정한다(아래 401/422 처리가 그 자리다).
  if (ref.read(authUserProvider).value == null) {
    final signedIn = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const SignInScreen()));
    if (signedIn != true || !context.mounted) return;
  }

  // 이미 매긴 점수가 있으면 시트를 그 값으로 연다. 실패하면(네트워크 등) 첫 평가로
  // 취급한다 — 이 조회 하나가 안 됐다고 평가 자체를 막을 이유는 아니다. 실패 사유는
  // 제출 시점에 다시 온다.
  var mine = MyRating();
  try {
    mine = await fetchMyRating(ref.read(universeApiProvider), game.gameId);
  } catch (_) {}
  if (!context.mounted) return;

  final scores = await showModalBottomSheet<Map<String, int>>(
    context: context,
    builder: (_) => _RatingSheet(name: game.name, initial: mine),
  );
  if (scores == null) return;

  final l10n = AppLocalizations.of(context);
  String? failure;
  try {
    await submitRating(
      ref.read(universeApiProvider),
      game.gameId,
      fun: scores['fun']!,
      function: scores['function']!,
      difficulty: scores['difficulty']!,
    );
  } on DioException catch (e) {
    // 작가는 자기 게임에 못 매기고(403), 비공개가 된 게임은 사라진다(404). 어느 쪽이든
    // 판단은 서버가 했고, 화면은 그 결과를 전할 뿐이다.
    //
    // 위에서 로그인을 확인하고 왔는데도 401/422가 오는 경우가 있다 — 토큰이 만료됐거나
    // 다른 기기에서 로그아웃된 것이다. 그때는 이유를 바꿔 말한다.
    final status = e.response?.statusCode;
    failure = (status == 401 || status == 422)
        ? l10n.sessionExpired
        : l10n.ratingSendFailed;
  } catch (_) {
    failure = l10n.ratingSendFailed;
  }
  if (!context.mounted) return;
  if (failure != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(failure)));
    return;
  }
  ref.invalidate(publicGamesProvider);
}

/// 세 축을 1~5로 받는다. 총괄이 정한 축 그대로 — 재미·기능·난이도.
class _RatingSheet extends StatefulWidget {
  const _RatingSheet({required this.name, required this.initial});

  final String name;
  final MyRating initial;

  @override
  State<_RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends State<_RatingSheet> {
  late final Map<String, int> _scores = initialRatingScores(widget.initial);

  /// 축 이름은 UI 언어를 탄다 — `static const`로 두면 한 벌로 굳는다.
  Map<String, String> _labels(AppLocalizations l10n) => {
        'fun': l10n.axisFun,
        'function': l10n.axisFunction,
        'difficulty': l10n.axisDifficulty,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.name, style: Theme.of(context).textTheme.titleMedium),
            if (widget.initial.hasRated)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 4),
                child: Text(
                  l10n.alreadyRated,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            for (final axis in _labels(l10n).keys)
              Row(
                children: [
                  SizedBox(width: 72, child: Text(_labels(l10n)[axis]!)),
                  Expanded(
                    child: Slider(
                      value: _scores[axis]!.toDouble(),
                      min: 1,
                      max: 5,
                      divisions: 4,
                      label: '${_scores[axis]}',
                      onChanged: (v) => setState(() => _scores[axis] = v.round()),
                    ),
                  ),
                ],
              ),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(Map.of(_scores)),
                child: Text(l10n.send),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 56, color: theme.colorScheme.primary),
          const SizedBox(height: 16),
          Text(text, style: theme.textTheme.bodyMedium),
          if (action != null) ...[const SizedBox(height: 8), action!],
        ],
      ),
    );
  }
}
