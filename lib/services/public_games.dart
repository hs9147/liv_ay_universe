import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';

/// 게임 섹션에 뜨는 공개 보드게임 한 건.
///
/// 백엔드가 주는 것은 목록이지 정의가 아니다 — 정의는 게임을 열 때 패키지로 받고,
/// 그 판정(스키마·참조)은 런타임 Loader가 한다. 여기서는 무엇이 있는지만 안다.
class PublicGame {
  const PublicGame({
    required this.gameId,
    required this.name,
    required this.version,
    this.publishedAt,
  });

  final String gameId;
  final String name;
  final int version;
  final DateTime? publishedAt;

  factory PublicGame.fromJson(Map<String, dynamic> json) {
    final published = json['published_at'];
    return PublicGame(
      gameId: json['game_id'] as String,
      // 이름이 비어 있어도 목록에서 사라지는 것보다 id라도 보이는 편이 낫다.
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? json['name'] as String
          : json['game_id'] as String,
      version: (json['version'] as num?)?.toInt() ?? 0,
      publishedAt: published is String ? DateTime.tryParse(published) : null,
    );
  }
}

/// app-api 루트. 배포마다 다르므로 빌드 시 주입한다:
///   flutter run --dart-define=LIVAY_API_BASE_URL=https://<host>
const apiBaseUrl = String.fromEnvironment('LIVAY_API_BASE_URL');

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient(baseUrl: apiBaseUrl));

/// 공개로 전환된 작업만 여기 있다. 발행했더라도 비공개면 나오지 않는다 —
/// 그게 기본값이므로 빈 목록은 정상 상태다.
final publicGamesProvider = FutureProvider<List<PublicGame>>((ref) async {
  final rows = await ref.read(apiClientProvider).getList('/api/v1/boardgames');
  return rows
      .cast<Map<String, dynamic>>()
      .map(PublicGame.fromJson)
      .toList(growable: false);
});
