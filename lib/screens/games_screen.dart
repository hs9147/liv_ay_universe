import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/auth.dart';
import '../services/public_games.dart';
import 'author_screen.dart';
import 'sign_in_screen.dart';

/// 게임 (VN 제외 — VN은 frontend 앱). Studio에서 작가가 공개로 전환한 보드게임이
/// 여기 뜬다. 작업은 비공개가 기본이고, 발행만으로는 오지 않는다.
///
/// 아직 실행은 못 한다: 정의를 받아 돌리는 것은 Unity as a Library 임베드(결정 26)
/// 이후다. 목록이 먼저 있는 이유는, 무엇이 공개돼 있는지 보이지 않으면 공개 전환이
/// 실제로 무슨 일을 하는지 확인할 방법이 없기 때문이다.
class GamesScreen extends ConsumerWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final games = ref.watch(publicGamesProvider);
    final theme = Theme.of(context);

    return SafeArea(
      child: games.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _Notice(
          icon: Icons.cloud_off_outlined,
          text: '목록을 불러오지 못했습니다.',
          action: TextButton(
            onPressed: () => ref.invalidate(publicGamesProvider),
            child: const Text('다시 시도'),
          ),
        ),
        data: (list) {
          if (list.isEmpty) {
            return const _Notice(
              icon: Icons.sports_esports_outlined,
              text: '아직 공개된 게임이 없습니다.',
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(publicGamesProvider),
            child: ListView.separated(
              itemCount: list.length + 1,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                if (i == list.length) {
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      '실행은 Unity 임베드(Phase 3) 이후입니다.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  );
                }
                final game = list[i];
                return ListTile(
                  leading: const Icon(Icons.sports_esports_outlined),
                  title: Text(game.name),
                  subtitle: Text(_ratingLine(game)),
                  // 만든 사람을 눌러 작가 페이지로. community 탭에는 아직 랜딩 목록이
                  // 없어서, 지금 작가 페이지에 닿는 길은 여기뿐이다.
                  onTap: game.ownerUid.isEmpty
                      ? null
                      : () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => AuthorScreen(authorUid: game.ownerUid),
                          )),
                  trailing: TextButton(
                    onPressed: () => _rate(context, ref, game),
                    child: const Text('평가'),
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
String _ratingLine(PublicGame game) {
  final r = game.rating;
  if (r.isEmpty) return 'v${game.version} · 평가 없음';
  if (!r.isPublic) return 'v${game.version} · 평가 ${r.count}명 · ${r.remaining}명 더 모이면 공개';
  return 'v${game.version} · 재미 ${r.fun} · 기능 ${r.function} · 난이도 ${r.difficulty} (${r.count}명)';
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
  var mine = const MyRating();
  try {
    mine = await fetchMyRating(ref.read(universeApiProvider), game.gameId);
  } catch (_) {}
  if (!context.mounted) return;

  final scores = await showModalBottomSheet<Map<String, int>>(
    context: context,
    builder: (_) => _RatingSheet(name: game.name, initial: mine),
  );
  if (scores == null) return;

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
        ? '로그인이 만료되었습니다. 다시 로그인해 주세요.'
        : '평가를 보내지 못했습니다.';
  } catch (_) {
    failure = '평가를 보내지 못했습니다.';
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

  static const _labels = {'fun': '재미', 'function': '기능', 'difficulty': '난이도'};

  @override
  Widget build(BuildContext context) {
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
                  '이미 매긴 평가입니다 — 다시 보내면 값이 바뀝니다.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            for (final axis in _labels.keys)
              Row(
                children: [
                  SizedBox(width: 72, child: Text(_labels[axis]!)),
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
                child: const Text('보내기'),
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
