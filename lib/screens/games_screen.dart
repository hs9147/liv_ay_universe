import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/public_games.dart';
import 'author_screen.dart';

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
  final scores = await showModalBottomSheet<Map<String, int>>(
    context: context,
    builder: (_) => _RatingSheet(name: game.name),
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
    // 목록은 로그인 없이 읽히지만 평가는 아니다 — 한 사람당 한 번, 작가는 자기 게임
    // 제외(결정 29·30)라 신원이 규칙의 일부다. 토큰이 없으면 서버가 401/422로 답하고,
    // 그때만 이유를 바꿔 말한다. **이 앱에는 아직 로그인 화면이 없어서** 지금 이
    // 안내는 막다른 길이지만, 이유를 뭉개는 것보다는 낫다. 로그인이 붙으면 여기가
    // 그 화면으로 보내는 자리다.
    final status = e.response?.statusCode;
    failure = (status == 401 || status == 422)
        ? '평가하려면 로그인이 필요합니다.'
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
  const _RatingSheet({required this.name});

  final String name;

  @override
  State<_RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends State<_RatingSheet> {
  final _scores = {'fun': 3, 'function': 3, 'difficulty': 3};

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
