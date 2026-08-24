/// 콘텐츠 고지 문구 (총괄 확정 2026-08 — 허구 및 AI 생성 표기).
///
/// **성격이 다른 두 가지를 한 자리에서 만든다.**
///
/// - **허구 고지**는 계산하지 않는다. 이 플랫폼에 올라오는 것은 전부 창작물이라
///   조건 없이 붙는다. 그래서 근거 필드가 비어 있어도 상세·열람 화면에는 남는다.
/// - **AI 고지**는 서버가 축별로 **증명 가능한 것만** 켜서 보낸 것만 말한다.
///   화면은 판정을 다시 하지 않는다 — 여기서 판정하면 같은 규칙이 두 벌이 된다.
///
/// 둘을 한 필드로 합치지 않은 이유: 합치면 AI 근거가 없는 작품은 허구 고지까지
/// 통째로 사라진다. 늘 붙어야 하는 쪽이 조건부가 되는 것은 뒤집힌 것이다.
///
/// **`textAiAssisted`를 "AI 생성"이라 쓰지 않는다.** 원문은 작가 것이고 AI가 한
/// 일은 나눈 것이라, 그렇게 쓰면 그 표시 자체가 허위표시가 된다. 이미지 축은
/// 반대로 실제 생성물이라 "AI로 생성한"이라고 그대로 쓴다.
class AiProvenance {
  const AiProvenance({this.images = false, this.textAiAssisted = false});

  /// 이미지가 AI 산출물이다.
  final bool images;

  /// 본문이 AI 추출을 거쳤다. **"AI가 썼다"가 아니다.**
  final bool textAiAssisted;

  /// AI 근거가 하나도 없다.
  ///
  /// 서버가 빈 맵을 보내는 경우가 있다 — 운영 전에 만들어진 것이라 기록이 없는
  /// 것이고(소급 안 함), 그건 "AI가 아니다"와 다르다. 어느 쪽이든 **근거 없이
  /// AI 표시를 붙이지는 않는다.** 허구 고지는 이것과 무관하게 붙는다.
  bool get isEmpty => !images && !textAiAssisted;

  /// 목록 한 줄에 얹는 표시 — AI 축만 말한다.
  ///
  /// 허구 고지는 여기 넣지 않는다. 모든 행이 같은 말을 달면 그 줄은 아무것도
  /// 구별해 주지 못하면서 제목 밑자리만 먹는다. 사람이 실제로 읽는 자리(상세·
  /// 열람)에서 문장으로 말한다.
  String get listLabel {
    if (images && textAiAssisted) return 'AI 생성 이미지 · AI 도움을 받은 구성';
    if (images) return 'AI 생성 이미지 포함';
    if (textAiAssisted) return 'AI 도움을 받은 구성';
    return '';
  }

  /// 상세·열람 화면의 고지 문장 — 허구부터, 그 다음 근거가 있는 AI 축.
  String get detailNotice {
    if (images && textAiAssisted) {
      return '허구의 창작물이며, AI로 생성한 이미지가 포함되어 있고 본문 구성에 '
          'AI 도구의 도움을 받았습니다.';
    }
    if (images) return '허구의 창작물이며, AI로 생성한 이미지가 포함되어 있습니다.';
    if (textAiAssisted) return '허구의 창작물이며, 본문 구성에 AI 도구의 도움을 받았습니다.';
    return '허구의 창작물입니다.';
  }

  factory AiProvenance.fromJson(Map<String, dynamic>? json) => AiProvenance(
        // 서버가 값을 안 주면 켜지 않는다 — 근거 없는 표시를 만들지 않는다.
        images: json?['images'] == true,
        textAiAssisted: json?['text_ai_assisted'] == true,
      );
}
