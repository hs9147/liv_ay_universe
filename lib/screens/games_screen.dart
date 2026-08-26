import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../services/api_client.dart';
import '../services/auth.dart';
import '../services/game_host.dart';
import '../services/community.dart';
import '../services/public_games.dart';
import '../services/vn_link.dart';
import 'author_screen.dart';
import 'community_work_tile.dart';
import 'game_rules_screen.dart';
import 'sign_in_screen.dart';

/// Games 탭 — **보드게임 · 월드 · VN 셋이 나란히 선다.**
///
/// 한 목록으로 섞지 않는다(Books가 전자책과 웹툰을 가른 것과 같은 이유). 노는
/// 방식이 셋 다 다르다: 보드게임은 판을 두고, 월드는 들어가 있고, VN은 읽는다.
/// 섞으면 무엇을 여는지 눌러 봐야 알게 된다.
///
/// 셋이 사는 곳도 다르다:
/// - **보드게임** — 여기서 목록을 받고 Unity 임베드가 실행한다(결정 26).
/// - **월드** — liv_ay_world의 샌드박스 런타임. 아직 열람용 목록 API가 없다
///   (world-api는 등록·입장·하역 같은 운영 라우트뿐이다). 그래서 지금은 사유만 적는다.
/// - **VN** — Liv-ay 본 앱(frontend)이 읽는다. 여기로 옮겨 오지 않고 **링크로 보낸다** —
///   같은 것을 두 앱이 각각 구현하면 둘이 어긋난다(결정 32).
class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DefaultTabController(
      length: 3,
      child: SafeArea(
        child: Column(
          children: [
            TabBar(tabs: [
              Tab(text: l10n.tabBoardgames),
              Tab(text: l10n.tabWorld),
              Tab(text: l10n.tabVn),
            ]),
            const Expanded(
              child: TabBarView(
                children: [_BoardgameList(), _WorldTab(), _VnTab()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 공개로 전환된 보드게임. 작업은 비공개가 기본이고, 발행만으로는 오지 않는다.
///
/// 실행은 Unity as a Library 네이티브 임베드가 받는다(결정 26) — [GameHost]가 그
/// 입구다. 임베드가 없는 빌드도 정상적으로 존재하므로, 그때는 실행 버튼을 내리고
/// 이유를 적는다. 눌러 놓고 30초 뒤에 실패하는 것보다 낫다.
class _BoardgameList extends ConsumerWidget {
  const _BoardgameList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final games = ref.watch(publicGamesProvider);
    final theme = Theme.of(context);
    // 아직 답이 오지 않았으면 없는 쪽으로 둔다. 없는데 있다고 그려서 누르게 하는 것이,
    // 있는데 잠깐 안 보이는 것보다 나쁘다.
    final embedded = ref.watch(gameHostAvailableProvider).value ?? false;

    return games.when(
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
                  // 제목은 발행된 정의의 로케일 맵에서 고른다. 앱 언어가 바뀌면
                  // 목록을 다시 받지 않고 이 줄만 다시 그려진다.
                  title: Text(game.nameFor(locale)),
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
                      // 임베드가 없어도 **규칙은 읽을 수 있다** — 못 띄우는 것과
                      // 무슨 게임인지 못 보는 것은 다른 문제다.
                      FilledButton(
                        onPressed: () =>
                            _openRules(context, ref, game, embedded: embedded),
                        child: Text(l10n.rules),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
      },
    );
  }
}

/// 월드 — liv_ay_world의 샌드박스 런타임.
///
/// **빈 목록이 아니라 "아직 못 본다"이다.** world-api에는 등록·입장·하역 같은
/// 운영 라우트만 있고 열람용 목록이 없다. 빈 목록으로 그리면 "월드가 하나도 없다"로
/// 읽히는데, 그건 사실이 아니라 우리가 아직 물어볼 곳이 없다는 뜻이다.
class _WorldTab extends StatelessWidget {
  const _WorldTab();

  @override
  Widget build(BuildContext context) => _Notice(
        icon: Icons.public_outlined,
        text: AppLocalizations.of(context).worldNotBrowsable,
      );
}

/// VN — 목록은 여기, **재생은 frontend 앱**.
///
/// 여기에 런타임을 두지 않는 이유와 링크 형식은 [openVn]에 있다. 이 화면이 하는
/// 일은 무엇이 있는지 보이고 넘기는 것뿐이다.
///
/// 목록은 커뮤니티 탭이 쓰는 것과 **같은 provider**다(`browseWorksProvider` —
/// `contents_public`의 공개 작품). 같은 목록을 두 번 만들면 정렬과 판정이 조용히
/// 갈린다(결정 32). 두 탭에 같은 작품이 뜨는 것은 중복이 아니라 문맥이 다른 것이다 —
/// 보드게임도 여기 목록과 작가 페이지 양쪽에 있다.
class _VnTab extends ConsumerWidget {
  const _VnTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final works = ref.watch(browseWorksProvider);

    return works.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _Notice(
        icon: Icons.cloud_off_outlined,
        text: l10n.listLoadFailed,
        action: TextButton(
          onPressed: () => ref.invalidate(browseWorksProvider),
          child: Text(l10n.retry),
        ),
      ),
      data: (list) {
        if (list.isEmpty) {
          return _Notice(
            icon: Icons.auto_stories_outlined,
            text: l10n.noPublicWorksYet,
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(browseWorksProvider),
          child: ListView.separated(
            itemCount: list.length + 1,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              // 마지막 줄은 **어디로 가는지 미리 말하는 자리**다. 누르고 나서
              // 다른 앱이 뜨면 잘못 눌렀다고 읽힌다.
              if (i == list.length) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    l10n.vnLivesInMainApp,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                );
              }
              final work = list[i];
              return CommunityWorkTile(
                work: work,
                trailing: FilledButton(
                  onPressed: () => _play(context, work.contentId),
                  child: Text(l10n.vnPlay),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

/// 앱이 없어 못 열린 것은 고장이 아니다 — 사유를 한 줄로 말하고 끝낸다.
Future<void> _play(BuildContext context, String contentId) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  if (await openVn(contentId)) return;
  messenger.showSnackBar(SnackBar(content: Text(l10n.vnOpenFailed)));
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

/// 게임을 연다 — **규칙을 먼저 보여주고**.
///
/// 목록에서 곧바로 실행하면 판이 뜬 뒤에야 무슨 게임인지 알게 된다. 51개가 전부 다른
/// 게임인데 안내는 "말을 누르고 노란 원을 누르라" 한 줄이다. 규칙 화면이 그 사이에
/// 선다 — 읽고 나서 거기서 실행을 누른다.
///
/// **로그인은 여기서 받지 않는다.** 규칙은 비로그인으로 읽히고(결정 33), 실행은
/// 규칙 화면이 받는다. 읽기만 하려는 사람에게 로그인을 물으면 목록을 연 이유가 사라진다.
Future<void> _openRules(BuildContext context, WidgetRef ref, PublicGame game,
    {required bool embedded}) async {
  await Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => GameRulesScreen(
      gameId: game.gameId,
      name: game.nameFor(Localizations.localeOf(context).languageCode),
      embedded: embedded,
    ),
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
    builder: (_) => _RatingSheet(
        name: game.nameFor(Localizations.localeOf(context).languageCode),
        initial: mine),
  );
  if (scores == null || !context.mounted) return;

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
  } catch (e) {
    // 작가는 자기 게임에 못 매기고, 비공개가 된 게임은 사라진다. 어느 쪽이든 판단은
    // 서버가 했고 화면은 그 결과를 전할 뿐이다 — 상태 번호를 여기서 다시 해석하지
    // 않는다(그 순서는 failureMessage 한 자리에 있다).
    failure = context.mounted
        ? failureMessage(context, e, l10n.ratingSendFailed)
        : l10n.ratingSendFailed;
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
