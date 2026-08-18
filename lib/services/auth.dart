import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 지금 누가 로그인해 있는가. 화면이 로그인 상태를 그리는 자리는 여기 하나다.
///
/// **로그인하지 않은 것과 아직 모르는 것과 Firebase가 없는 것을 화면에서는 같게 본다**
/// — 셋 다 "계정 없음"으로 그린다. Firebase가 구성되지 않은 환경(로컬 스캐폴드,
/// 위젯 테스트)에서는 이 provider가 오류로 끝나는데, `valueOrNull`이 그때도 null을
/// 주므로 화면은 로그인 버튼을 그린다. `main.dart`가 Firebase 초기화 실패를 삼키고
/// 셸을 띄우는 것과 같은 태도다.
///
/// 실제로 매길 수 있는지는 여전히 서버가 정한다(결정 29·30). 여기 있는 것은 토큰이
/// 있는지뿐이다.
///
/// 셸이 앱이 뜨는 동안 계속 구독하므로, 다른 화면이 `read`로 물어볼 때는 이미 값이
/// 와 있다. 셸 없이 화면 하나만 띄우면 첫 순간에는 아직 로딩이라 "계정 없음"으로
/// 보인다 — 그때는 로그인 화면을 한 번 더 보게 될 뿐 잘못된 요청이 나가지는 않는다.
final authUserProvider = StreamProvider<User?>(
    (ref) => FirebaseAuth.instance.authStateChanges());

Future<void> signOut() => FirebaseAuth.instance.signOut();
