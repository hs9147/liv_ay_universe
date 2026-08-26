import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';

/// 게임 섹션에 뜨는 공개 보드게임 한 건.
///
/// 백엔드가 주는 것은 목록이지 정의가 아니다 — 정의는 게임을 열 때 패키지로 받고,
/// 그 판정(스키마·참조)은 런타임 Loader가 한다. 여기서는 무엇이 있는지만 안다.
/// 플레이한 사람들이 매긴 공개 평가. 에디터의 자동 평가는 여기 오지 않는다 —
/// 그건 작가만 보는 것이고 서버에 저장되지도 않는다.
///
/// 상태가 셋이고 셋 다 다르다:
/// - 아무도 안 매김(count 0)
/// - 매긴 사람은 있지만 아직 최소 인원에 못 미침 — 인원수만 오고 평균은 null
/// - 공개 — 평균이 온다
///
/// 최소 인원은 서버가 `min_count`로 같이 보낸다. 여기 상수로 베껴 두면 서버가 바꿔도
/// 화면은 옛 숫자를 말한다.
class Rating {
  const Rating({
    required this.count,
    required this.minCount,
    this.fun,
    this.function,
    this.difficulty,
  });

  final int count;
  final int minCount;
  final double? fun;
  final double? function;
  final double? difficulty;

  bool get isEmpty => count == 0;

  /// 평균이 왔는가. 0점과 "아직 공개 전"을 가르는 것이 이 한 줄이다.
  bool get isPublic => fun != null;

  /// 공개까지 남은 인원.
  int get remaining => (minCount - count).clamp(0, minCount);

  factory Rating.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const Rating(count: 0, minCount: 0);
    double? axis(String key) => (json[key] as num?)?.toDouble();
    return Rating(
      count: (json['count'] as num?)?.toInt() ?? 0,
      minCount: (json['min_count'] as num?)?.toInt() ?? 0,
      fun: axis('fun'),
      function: axis('function'),
      difficulty: axis('difficulty'),
    );
  }
}

/// 서버가 준 로케일 맵을 걸러 담는다. 빈 문자열은 버린다 — 있는데 빈 것과
/// 없는 것을 같게 다뤄야 [PublicGame.nameFor]의 폴백이 한 번에 끝난다.
Map<String, String> _names(Object? raw) {
  if (raw is! Map) return const {};
  final out = <String, String>{};
  raw.forEach((k, v) {
    if (k is String && v is String && v.trim().isNotEmpty) out[k] = v;
  });
  return out;
}

class PublicGame {
  const PublicGame({
    required this.gameId,
    required String name,
    required this.version,
    this.names = const {},
    this.ownerUid = '',
    this.publishedAt,
    this.rating = const Rating(count: 0, minCount: 0),
  }) : fallbackName = name;

  final String gameId;

  /// 작가가 Studio 생성 다이얼로그에 친 작업실 라벨. **번역이 없다.**
  /// 화면에 직접 쓰지 말 것 — [nameFor]의 마지막 폴백일 뿐이다. 이름을
  /// `fallbackName`으로 둔 이유가 그것이다. `game.name`이 컴파일되지 않아야
  /// 로케일을 빠뜨린 자리가 화면이 아니라 컴파일러에서 걸린다.
  final String fallbackName;

  /// 발행된 정의의 `metadata.name` — 계약이 정한 로케일 맵이다.
  /// 서버가 고르지 않고 맵째 보내므로 언어를 바꿔도 목록을 다시 받지 않는다.
  final Map<String, String> names;

  final int version;

  /// 만든 사람. community 작가 페이지로 넘어가는 유일한 진입점이다 — 목록에서
  /// 작가를 알 수 있는 자리가 여기뿐이다.
  final String ownerUid;
  final DateTime? publishedAt;
  final Rating rating;

  /// 이 로케일로 보여 줄 제목.
  ///
  /// 서버의 `_localized`(boardgame_rulebook_service.py)와 **같은 순서**다:
  /// 요청 로케일 → ko → 아무거나. 규칙이 두 언어에 사본으로 존재하지만(결정 32),
  /// 고르는 일이 클라이언트에 있는 것이 설계이므로 피할 수 없다 — 서버가 고르면
  /// 언어를 바꿀 때마다 목록을 다시 받아야 한다.
  ///
  /// 맵이 비는 경우: 계약상 발행된 게임은 `metadata.name`을 반드시 갖지만,
  /// 서버가 옛 형식을 주는 동안이나 초안 정의가 깨져 있을 때 빌 수 있다.
  /// 그때는 작업실 라벨로 떨어진다 — 제목이 없는 줄을 그리는 것보다 낫다.
  String nameFor(String locale) =>
      names[locale] ?? names['ko'] ?? (names.isNotEmpty ? names.values.first : fallbackName);

  factory PublicGame.fromJson(Map<String, dynamic> json) {
    final published = json['published_at'];
    return PublicGame(
      gameId: json['game_id'] as String,
      // 이름이 비어 있어도 목록에서 사라지는 것보다 id라도 보이는 편이 낫다.
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? json['name'] as String
          : json['game_id'] as String,
      names: _names(json['names']),
      version: (json['version'] as num?)?.toInt() ?? 0,
      ownerUid: (json['owner_uid'] as String?) ?? '',
      publishedAt: published is String ? DateTime.tryParse(published) : null,
      rating: Rating.fromJson(json['rating'] as Map<String, dynamic>?),
    );
  }
}

/// universe-api(⑤ `liv-ay-universe-api`) 루트. 배포마다 다르므로 빌드 시 주입한다:
///   flutter run --dart-define=LIVAY_UNIVERSE_API_URL=https://<host>
///
/// 열람 계열(게임 목록·패키지·평가, 이후 books/reels/community)이 전부 여기다.
/// **상점·지갑은 여기가 아니라 app-api를 직접 부른다** — 재화에 네트워크 경계를 넣지
/// 않는다는 결정이고(분산 체제 v1.0 §1.3), 그 클라이언트는 shop 섹션을 지을 때
/// 두 번째 provider로 추가한다. 부르는 곳이 생기기 전에 미리 만들지 않는다.
const universeApiBaseUrl = String.fromEnvironment('LIVAY_UNIVERSE_API_URL');

final universeApiProvider =
    Provider<ApiClient>((ref) => ApiClient(baseUrl: universeApiBaseUrl));

/// 공개로 전환된 작업만 여기 있다. 발행했더라도 비공개면 나오지 않는다 —
/// 그게 기본값이므로 빈 목록은 정상 상태다.
final publicGamesProvider = FutureProvider<List<PublicGame>>((ref) async {
  final rows = await ref.read(universeApiProvider).getList('/api/v1/boardgames');
  return rows
      .cast<Map<String, dynamic>>()
      .map(PublicGame.fromJson)
      .toList(growable: false);
});

/// 내가 이 게임에 이미 매긴 점수. 매긴 적이 없으면 세 축 다 `null`이다 — 0이 아니다.
/// 0으로 두면 안 매긴 사람이 최저점을 준 것처럼 보인다(§Rating.isEmpty와 같은 이유).
class MyRating {
  const MyRating({this.fun, this.function, this.difficulty});

  final int? fun;
  final int? function;
  final int? difficulty;

  /// 매긴 적이 있는가. 시트에 "이미 매김" 문구를 넣을지는 이걸로 가른다.
  bool get hasRated => fun != null;

  factory MyRating.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const MyRating();
    int? axis(String key) => (json[key] as num?)?.toInt();
    return MyRating(fun: axis('fun'), function: axis('function'), difficulty: axis('difficulty'));
  }
}

/// 평가 시트를 열 때 쓸 초기값. 매긴 적 없는 축은 3(중간값)으로 채운다 — 매긴 축은
/// 그 점수 그대로.
Map<String, int> initialRatingScores(MyRating mine) => {
      'fun': mine.fun ?? 3,
      'function': mine.function ?? 3,
      'difficulty': mine.difficulty ?? 3,
    };

/// 내가 이 게임에 이미 매긴 점수를 읽는다. 평가 시트를 열 때 초기값으로 쓴다.
/// 비공개로 바뀐 게임이나 매긴 적 없는 게임도 각자의 방식으로 응답하므로(404 / mine=null)
/// 호출하는 쪽에서 실패를 첫 평가로 취급해도 된다.
Future<MyRating> fetchMyRating(ApiClient client, String gameId) async {
  final res = await client.getJson('/api/v1/boardgames/$gameId/rating');
  return MyRating.fromJson(res['mine'] as Map<String, dynamic>?);
}

/// 평가를 보내고, 갱신된 집계를 받는다.
///
/// 작가는 자기 게임에 못 매기고(403), 비공개 게임에는 아무도 못 매긴다(404) —
/// 그 판단은 서버가 한다. 여기서 미리 숨기지 않는 것은, 목록에 뜬 게임은 이미
/// 공개된 게임이고 화면이 서버 규칙을 흉내 내기 시작하면 둘이 갈라지기 때문이다.
Future<Rating> submitRating(
  ApiClient client,
  String gameId, {
  required int fun,
  required int function,
  required int difficulty,
}) async {
  final res = await client.putJson(
    '/api/v1/boardgames/$gameId/rating',
    {'fun': fun, 'function': function, 'difficulty': difficulty},
  );
  return Rating.fromJson(res['aggregate'] as Map<String, dynamic>?);
}
