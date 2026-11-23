import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// society(페르소나 세계) 읽기 API 루트. 빌드 시 주입한다:
///   flutter run --dart-define-from-file=.env    (저장소 루트의 .env가 준다)
///
/// **비어 있으면 세계 페이지로 가는 입구를 그리지 않는다.** 없는 주소로 열어
/// "불러오지 못했습니다"를 보여 주는 것보다 입구가 없는 편이 정직하다.
const societyBaseUrl = String.fromEnvironment('SOCIETY_URL');

/// 검사가 입구 유무를 갈아 끼울 자리. `String.fromEnvironment`는 컴파일 시점에
/// 박혀서 검사 안에서 바꿀 수 없다.
final societyBaseUrlProvider = Provider<String>((ref) => societyBaseUrl);

/// 세계 시계 — 자전(설계 초안 §3.1). `now_world`는 서버가 환산해 준 그 세계의
/// 지금이다. 세계 고유 달력일 수 있으므로 **해석하지 않고 그대로 보여 준다.**
class WorldClock {
  const WorldClock({
    required this.mode,
    this.rate = 1,
    this.epochRef,
    this.epochWorld,
    this.calendar,
    this.nowWorld,
  });

  final String mode;
  final double rate;
  final String? epochRef;
  final String? epochWorld;
  final String? calendar;
  final String? nowWorld;

  factory WorldClock.fromJson(Map<String, dynamic> json) => WorldClock(
    mode: (json['mode'] as String?) ?? '',
    rate: (json['rate'] as num?)?.toDouble() ?? 1,
    epochRef: json['epoch_ref'] as String?,
    epochWorld: json['epoch_world'] as String?,
    calendar: json['calendar'] as String?,
    nowWorld: json['now_world'] as String?,
  );
}

class WorldPlace {
  const WorldPlace({required this.name, this.description = '', this.location});

  final String name;
  final String description;
  final String? location;

  factory WorldPlace.fromJson(Map<String, dynamic> json) => WorldPlace(
    name: (json['name'] as String?) ?? '',
    description: (json['description'] as String?) ?? '',
    location: _locationLabel(json['location']),
  );

  /// society는 `{label, lat, lon, resolved?}`로 준다. 문자열이 와도 읽는다.
  static String? _locationLabel(Object? v) {
    if (v is String) return v;
    if (v is Map) return (v['resolved'] ?? v['label']) as String?;
    return null;
  }
}

/// 공전(설계 초안 §3.2). 시간은 전부 기준(현실) 시계의 시간 단위다.
class WorldOrbit {
  const WorldOrbit({
    required this.periodHours,
    required this.windowHours,
    this.phaseHours = 0,
  });

  final double periodHours;
  final double windowHours;
  final double phaseHours;

  factory WorldOrbit.fromJson(Map<String, dynamic> json) => WorldOrbit(
    periodHours: (json['period_hours'] as num?)?.toDouble() ?? 0,
    windowHours: (json['window_hours'] as num?)?.toDouble() ?? 0,
    phaseHours: (json['phase_hours'] as num?)?.toDouble() ?? 0,
  );
}

/// 세계 사이 연결. 열렸는지·언제 바뀌는지는 **서버가 계산한 값을 그대로 쓴다** —
/// 궤도 공식을 여기 한 벌 더 쓰면 한쪽만 고쳐진다.
class WorldLink {
  const WorldLink({
    required this.from,
    required this.to,
    this.movement = false,
    this.messaging = false,
    this.oneWay = false,
    this.hold = false,
    this.orbit,
    this.open = false,
    this.nextChange,
  });

  final String from;
  final String to;
  final bool movement;
  final bool messaging;
  final bool oneWay;
  final bool hold;

  /// 없으면 늘 열린 연결이다.
  final WorldOrbit? orbit;
  final bool open;

  /// 다음에 열리거나 닫히는 시각. 늘 열린 연결이면 null.
  final DateTime? nextChange;

  factory WorldLink.fromJson(Map<String, dynamic> json) {
    final orbit = json['orbit'];
    final next = json['next_change'];
    return WorldLink(
      from: (json['from'] as String?) ?? '',
      to: (json['to'] as String?) ?? '',
      movement: json['movement'] == true,
      messaging: json['messaging'] == true,
      oneWay: json['one_way'] == true,
      hold: json['hold'] == true,
      orbit: orbit is Map<String, dynamic> ? WorldOrbit.fromJson(orbit) : null,
      open: json['open'] == true,
      nextChange: next is String ? DateTime.tryParse(next) : null,
    );
  }
}

class SocietyWorld {
  const SocietyWorld({
    required this.name,
    this.description = '',
    this.clock,
    this.places = const [],
    this.links = const [],
  });

  final String name;
  final String description;
  final WorldClock? clock;
  final List<WorldPlace> places;
  final List<WorldLink> links;

  static List<T> _list<T>(Object? raw, T Function(Map<String, dynamic>) of) =>
      ((raw as List<dynamic>?) ?? const [])
          .cast<Map<String, dynamic>>()
          .map(of)
          .toList(growable: false);

  factory SocietyWorld.fromJson(Map<String, dynamic> json) {
    final clock = json['clock'];
    return SocietyWorld(
      name: (json['name'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      clock: clock is Map<String, dynamic> ? WorldClock.fromJson(clock) : null,
      places: _list(json['places'], WorldPlace.fromJson),
      links: _list(json['links'], WorldLink.fromJson),
    );
  }
}

/// 세계 목록. [ApiClient]를 쓰지 않는다 — 그것은 우리 백엔드용 재시도·갱신 규칙을
/// 함께 붙인다. 공개 주소의 society는 허용된 계정만 읽게 하므로 Firebase ID 토큰만
/// 따로 싣는다.
final worldsProvider = FutureProvider<List<SocietyWorld>>((ref) async {
  final user = FirebaseAuth.instance.currentUser;
  final token = user == null ? null : await user.getIdToken();
  final dio = Dio(
    BaseOptions(
      baseUrl: ref.read(societyBaseUrlProvider),
      headers: token == null ? null : {'Authorization': 'Bearer $token'},
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );
  final res = await dio.get<List<dynamic>>('/api/worlds');
  return (res.data ?? const [])
      .cast<Map<String, dynamic>>()
      .map(SocietyWorld.fromJson)
      .toList(growable: false);
});
