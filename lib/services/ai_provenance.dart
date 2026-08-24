/// 생성형 AI 산출물 표시 (총괄 확정 2026-08 — 권고안 3번).
///
/// 서버가 축별로 **증명 가능한 것만** 켜서 보낸다. 화면은 그걸 사람 말로 옮기기만
/// 하고, 판정을 다시 하지 않는다 — 여기서 판정하면 같은 규칙이 두 벌이 된다.
///
/// **문구는 잠정이다.** 정확한 표현·표시 범위는 법무 확인 사항이라 운영 전 체크리스트
/// (§11)에 게이트로 걸려 있다. 특히 `textAiAssisted`를 그냥 "AI 생성"으로 쓰면
/// **그 표시 자체가 허위표시**가 된다 — 원문은 작가 것이고 AI가 한 일은 나눈 것이다.
/// 문구가 확정되면 이 파일의 문자열만 바꾼다.
class AiProvenance {
  const AiProvenance({this.images = false, this.textAiAssisted = false});

  /// 이미지가 AI 산출물이다.
  final bool images;

  /// 본문이 AI 추출을 거쳤다. **"AI가 썼다"가 아니다.**
  final bool textAiAssisted;

  /// 근거가 하나도 없으면 아무것도 표시하지 않는다.
  ///
  /// 서버가 빈 맵을 보내는 경우가 있다 — 운영 전에 만들어진 것이라 기록이 없는
  /// 것이고(소급 안 함), 그건 "AI가 아니다"와 다르다. 어느 쪽이든 **근거 없이
  /// 라벨을 붙이지는 않는다.**
  bool get isEmpty => !images && !textAiAssisted;

  /// 화면에 뜨는 줄. 축이 둘 다면 한 줄로 합친다 — 라벨 두 개를 나란히 붙이면
  /// 목록에서 제목보다 표시가 길어진다.
  String get label {
    if (images && textAiAssisted) return 'AI 생성 이미지 · AI 도움을 받은 구성';
    if (images) return 'AI 생성 이미지 포함';
    if (textAiAssisted) return 'AI 도움을 받은 구성';
    return '';
  }

  factory AiProvenance.fromJson(Map<String, dynamic>? json) => AiProvenance(
        // 서버가 값을 안 주면 켜지 않는다 — 근거 없는 표시를 만들지 않는다.
        images: json?['images'] == true,
        textAiAssisted: json?['text_ai_assisted'] == true,
      );
}
