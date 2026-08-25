import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/services/game_host.dart';

/// 이벤트 문자열을 푸는 자리 하나만 본다. 채널 너머(네이티브·Unity)는 여기서 못
/// 돌리지만, **사유가 화면까지 그대로 오는가**는 여기서 갈린다 — F2가 되살린 구분을
/// 파싱이 뭉개면 401도 404도 "게임을 열지 못했습니다"가 된다.
void main() {
  test('ready는 정의 id를 싣고 온다', () {
    final e = GameHostEvent.fromJson('{"type":"ready","message":"bg_1"}');
    expect(e.type, GameHostEventType.ready);
    expect(e.message, 'bg_1');
  });

  test('error의 사유는 서버가 준 문구 그대로 남는다', () {
    // F2에서 실제로 나온 문자열이다 — 콜론·괄호가 섞여 있고, 이게 깨지면 사유가
    // 사라진다(F3이 고친 자리).
    const raw = r'{"type":"error","message":"fetch failed (401): HTTP/1.1 401 Unauthorized"}';
    final e = GameHostEvent.fromJson(raw);
    expect(e.type, GameHostEventType.error);
    expect(e.message, 'fetch failed (401): HTTP/1.1 401 Unauthorized');
  });

  test('역슬래시가 낀 사유도 살아서 온다', () {
    // F3의 남은 항목: 역슬래시를 일부러 넣어 본 적이 없었다. Newtonsoft가 이스케이프한
    // 것을 Dart가 되돌리는지 확인한다.
    const raw = r'{"type":"error","message":"bad path C:\\livay\\game"}';
    final e = GameHostEvent.fromJson(raw);
    expect(e.message, r'bad path C:\livay\game');
  });

  test('quit은 메시지가 비어 있다', () {
    final e = GameHostEvent.fromJson('{"type":"quit","message":""}');
    expect(e.type, GameHostEventType.quit);
    expect(e.message, isEmpty);
  });

  test('모르는 type을 ready로 착각하지 않는다', () {
    // 삼키면 화면이 로딩에 갇힌다. 모른다고 말해야 화면이 끝낼 수 있다.
    final e = GameHostEvent.fromJson('{"type":"progress","message":"50%"}');
    expect(e.type, GameHostEventType.unknown);
  });

  test('깨진 JSON은 원문을 달고 unknown으로 온다', () {
    // 여기 오면 GameBridge의 직렬화가 깨진 것이다. 조용히 버리면 원인을 잃는다.
    final e = GameHostEvent.fromJson('{"type":"error",');
    expect(e.type, GameHostEventType.unknown);
    expect(e.message, contains('{"type":"error",'));
  });
}
