/// 콘텐츠 고지 문구 (총괄 확정 2026-08 — 허구 및 AI 생성 표기).
///
/// **성격이 다른 두 가지를 한 자리에서 만든다.**
///
/// - **허구 고지**는 계산하지 않는다. 이 플랫폼에 올라오는 것은 전부 창작물이라
///   조건 없이 붙는다. 그래서 AI 근거가 없어도 상세·열람 화면에는 남는다.
/// - **AI 고지**는 서버가 **증명 가능한 것만** 켜서 보낸 것만 말한다. 화면은
///   판정을 다시 하지 않는다 — 여기서 판정하면 같은 규칙이 두 벌이 된다.
///
/// 둘을 한 필드로 합치지 않은 이유: 합치면 AI 근거가 없는 작품은 허구 고지까지
/// 통째로 사라진다. 늘 붙어야 하는 쪽이 조건부가 되는 것은 뒤집힌 것이다.
///
/// **텍스트 축은 여기서 말하지 않는다**(총괄 확정 2026-08). 서버는 `origin.kind`로
/// AI 추출 여부를 계속 기록하지만 그건 **내부 기록**이다 — 원문은 작가 것이고 AI가
/// 한 일은 나눈 것이라, 읽는 사람에게 알릴 생성물이 아니다. 표시가 필요한 것은
/// 실제 생성물인 이미지 쪽이다.
///
/// **문구는 한국어·영어 두 벌이고 뜻이 같아야 한다.** 한쪽만 고치면 같은 작품이
/// 언어에 따라 다른 것을 주장하게 된다. 그래서 두 문장을 나란히 둔다.
///
/// 어느 쪽을 낼지는 화면이 정한다([ContentNotice]) — 이 파일은 문구만 만든다.
class AiProvenance {
  const AiProvenance({this.images = false});

  /// 이미지가 AI 산출물이다.
  final bool images;

  /// AI 근거가 없다.
  ///
  /// 서버가 빈 맵을 보내는 경우가 있다 — 운영 전에 만들어진 것이라 기록이 없는
  /// 것이고(소급 안 함), 그건 "AI가 아니다"와 다르다. 어느 쪽이든 **근거 없이
  /// AI 표시를 붙이지는 않는다.** 허구 고지는 이것과 무관하게 붙는다.
  bool get isEmpty => !images;

  /// 목록 한 줄에 얹는 표시 — AI 축만 말한다.
  ///
  /// 허구 고지는 여기 넣지 않는다. 모든 행이 같은 말을 달면 그 줄은 아무것도
  /// 구별해 주지 못하면서 제목 밑자리만 먹는다. 사람이 실제로 읽는 자리(상세·
  /// 열람)에서 문장으로 말한다.
  String listLabel({bool english = false}) => images
      ? (english ? 'Includes AI-generated images' : 'AI 생성 이미지 포함')
      : '';

  /// 상세·열람 화면의 고지 문장 — 허구부터, 근거가 있으면 이미지 축을 잇는다.
  String detailNotice({bool english = false}) {
    if (english) {
      return images
          ? 'This is a work of fiction and includes AI-generated images.'
          : 'This is a work of fiction.';
    }
    return images
        ? '허구의 창작물이며, AI로 생성한 이미지가 포함되어 있습니다.'
        : '허구의 창작물입니다.';
  }

  factory AiProvenance.fromJson(Map<String, dynamic>? json) => AiProvenance(
        // 서버가 값을 안 주면 켜지 않는다 — 근거 없는 표시를 만들지 않는다.
        images: json?['images'] == true,
      );
}
