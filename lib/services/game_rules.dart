import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'public_games.dart' show universeApiProvider;

/// 게임 규칙 — **실행을 누르기 전에** 읽는 것.
///
/// 목록은 이름과 평점만 준다. 그것만 보고 실행하면 51개가 전부 다른 게임인데 안내는
/// "말을 누르고 노란 원을 누르라" 한 줄이다. 평가(재미·기능·난이도)를 매기게 하면서
/// 규칙을 안 주는 것도 앞뒤가 맞지 않는다.
///
/// **문장은 서버가 만든다.** 여기서 프리미티브를 사람 말로 옮기면 그 표가 서버·Studio·
/// 여기 세 곳에 생기고, 계약이 프리미티브를 늘릴 때 세 곳을 다 고쳐야 한다. 앱은 받은
/// 것을 그리기만 한다.
///
/// 비로그인으로 읽힌다(결정 33) — 목록과 같은 자리다.
class RuleLine {
  const RuleLine({this.label = '', required this.text});

  /// 수 id처럼 줄 앞에 세우는 이름. 없으면 줄 전체가 본문이다.
  final String label;
  final String text;

  factory RuleLine.fromJson(Map<String, dynamic> json) => RuleLine(
        label: (json['label'] as String?) ?? '',
        text: (json['text'] as String?) ?? '',
      );
}

class RuleSection {
  const RuleSection({required this.key, required this.title, required this.lines});

  /// 'actions' | 'ending' | 'scoring' — 화면이 순서를 정할 때 쓴다.
  final String key;
  final String title;
  final List<RuleLine> lines;

  factory RuleSection.fromJson(Map<String, dynamic> json) => RuleSection(
        key: (json['key'] as String?) ?? '',
        title: (json['title'] as String?) ?? '',
        lines: ((json['lines'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(RuleLine.fromJson)
            .toList(growable: false),
      );
}

class GameRules {
  const GameRules({required this.title, required this.players, required this.sections});

  final String title;
  final int players;
  final List<RuleSection> sections;

  bool get isEmpty => sections.isEmpty;

  factory GameRules.fromJson(Map<String, dynamic> json) => GameRules(
        title: (json['title'] as String?) ?? '',
        players: (json['players'] as num?)?.toInt() ?? 0,
        sections: ((json['sections'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(RuleSection.fromJson)
            .toList(growable: false),
      );
}

/// 게임 하나의 규칙. 화면 언어로 받는다 — 서버가 그 언어로 문장을 만든다.
final gameRulesProvider =
    FutureProvider.family<GameRules, ({String gameId, String locale})>((ref, arg) async {
  final res = await ref.read(universeApiProvider).getJson(
        '/api/v1/boardgames/${arg.gameId}/rules',
        query: {'locale': arg.locale},
      );
  return GameRules.fromJson(res);
});
