import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/screens/author_screen.dart';
import 'package:liv_ay_universe/screens/work_screen.dart';
import 'package:liv_ay_universe/services/community.dart';
import 'package:liv_ay_universe/services/public_games.dart';

import 'support/app.dart';

Widget _screen(AuthorPage page, {WorkPage? work}) => ProviderScope(
      overrides: [
        authorPageProvider('a1').overrideWith((ref) async => page),
        if (work != null)
          workPageProvider(work.work.contentId)
              .overrideWith((ref) async => work),
      ],
      child: testApp(AuthorScreen(authorUid: 'a1')),
    );

Widget _workScreen(WorkPage page) => ProviderScope(
      overrides: [
        workPageProvider('c1').overrideWith((ref) async => page),
      ],
      child: testApp(WorkScreen(contentId: 'c1')),
    );

void main() {
  testWidgets('작가가 공개한 작품이 목록에 뜬다', (tester) async {
    await tester.pumpWidget(_screen(const AuthorPage(
      authorUid: 'a1',
      nickname: '달빛작가',
      works: [
        CommunityWork(
          contentId: 'c1',
          title: '달빛 아래',
          synopsis: '어느 밤의 이야기',
          avgRating: 4.2,
          ratingCount: 11,
        ),
      ],
    )));
    await tester.pumpAndSettle();

    expect(find.text('달빛 아래'), findsOneWidget);
    expect(find.textContaining('★ 4.2'), findsOneWidget);
    expect(find.textContaining('11명'), findsOneWidget);
  });

  testWidgets('공개한 작품이 없어도 오류가 아니다', (tester) async {
    // 발행을 내린 작가와 없는 작가는 구분할 수 없다. 빈 페이지가 둘 다에 맞는 답이다.
    await tester.pumpWidget(_screen(const AuthorPage(authorUid: 'a1', nickname: '조용한작가')));
    await tester.pumpAndSettle();

    expect(find.text('공개된 작품이 없습니다.'), findsOneWidget);
  });

  testWidgets('평가가 없는 작품을 0점으로 그리지 않는다', (tester) async {
    await tester.pumpWidget(_screen(const AuthorPage(
      authorUid: 'a1',
      works: [CommunityWork(contentId: 'c1', title: '새 작품')],
    )));
    await tester.pumpAndSettle();

    expect(find.textContaining('평가 없음'), findsOneWidget);
    expect(find.textContaining('★'), findsNothing);
  });

  testWidgets('2차 창작은 출처를 밝힌다', (tester) async {
    // 결정 22 — community에 출처를 명시한다.
    await tester.pumpWidget(_screen(const AuthorPage(
      authorUid: 'a1',
      works: [
        CommunityWork(
          contentId: 'c1',
          title: '팬이 쓴 이야기',
          origin: {'kind': 'fan', 'source_content_id': 'c0'},
        ),
      ],
    )));
    await tester.pumpAndSettle();

    expect(find.textContaining('2차 창작'), findsOneWidget);
  });

  test('서버의 열람 투영을 읽는다', () {
    final work = CommunityWork.fromJson(const {
      'content_id': 'c1',
      'title': '달빛 아래',
      'synopsis': '어느 밤',
      'thumbnail_url': 'https://x/t.png',
      'author_nickname': '달빛작가',
      'avg_rating': 4.2,
      'rating_count': 11,
      'origin': null,
    });

    expect(work.contentId, 'c1');
    expect(work.title, '달빛 아래');
    expect(work.authorNickname, '달빛작가');
    expect(work.avgRating, 4.2);
    expect(work.isFanWork, isFalse);
  });

  test('제목이 비어도 목록에서 사라지지 않는다', () {
    final work = CommunityWork.fromJson(const {'content_id': 'c1', 'title': '  '});
    expect(work.title, 'c1');
  });

  testWidgets('작품을 누르면 작품 페이지로 간다', (tester) async {
    await tester.pumpWidget(_screen(
      const AuthorPage(
        authorUid: 'a1',
        works: [CommunityWork(contentId: 'c1', title: '달빛 아래')],
      ),
      work: const WorkPage(
        work: CommunityWork(contentId: 'c1', title: '달빛 아래', synopsis: '어느 밤'),
        era: '현대',
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('달빛 아래'));
    await tester.pumpAndSettle();

    expect(find.text('어느 밤'), findsOneWidget);
    expect(find.text('현대'), findsOneWidget);
  });

  testWidgets('작품 페이지는 읽는 사람에게 필요한 것을 보인다', (tester) async {
    await tester.pumpWidget(_workScreen(const WorkPage(
      work: CommunityWork(
        contentId: 'c1',
        title: '달빛 아래',
        synopsis: '어느 밤의 이야기',
        authorNickname: '달빛작가',
        avgRating: 4.2,
        ratingCount: 11,
      ),
      era: '현대',
      backgroundDescription: '골목',
    )));
    await tester.pumpAndSettle();

    expect(find.text('어느 밤의 이야기'), findsOneWidget);
    expect(find.textContaining('달빛작가'), findsOneWidget);
    expect(find.textContaining('★ 4.2 (11명)'), findsOneWidget);
    expect(find.text('현대'), findsOneWidget);
    expect(find.text('골목'), findsOneWidget);
  });

  testWidgets('작가 이름을 누르면 작가 페이지로 간다', (tester) async {
    // 커뮤니티 탭 랜딩에서 바로 작품으로 올 수 있게 되면서, 여기서 작가 페이지로
    // 돌아갈 길이 따로 필요해졌다 — 예전에는 뒤로 가기가 그 자리였다.
    await tester.pumpWidget(ProviderScope(
      overrides: [
        workPageProvider('c1').overrideWith((ref) async => const WorkPage(
              work: CommunityWork(
                contentId: 'c1', title: '달빛 아래', authorUid: 'a1', authorNickname: '달빛작가',
              ),
            )),
        authorPageProvider('a1')
            .overrideWith((ref) async => const AuthorPage(authorUid: 'a1', nickname: '달빛작가')),
      ],
      child: testApp(WorkScreen(contentId: 'c1')),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('달빛작가'));
    await tester.pumpAndSettle();

    expect(find.text('공개된 작품이 없습니다.'), findsOneWidget);   // AuthorScreen이 떴다
  });

  testWidgets('작가 uid가 없으면 이름을 눌러도 아무 일도 없다', (tester) async {
    await tester.pumpWidget(_workScreen(const WorkPage(
      work: CommunityWork(
          contentId: 'c1', title: '달빛 아래', authorNickname: '이름만 있는 작가'),
    )));
    await tester.pumpAndSettle();

    // 전에는 화면 전체에 InkWell이 없는지로 봤다. 그건 이 화면에 누를 것이
    // 하나도 없던 시절의 대리 지표였고, 플레이 버튼이 생기면서 깨졌다 —
    // 버튼도 InkWell을 쓴다. **묻고 싶은 것은 이름이 링크가 아니라는 것**이므로
    // 이름을 직접 누르고 아무 데도 가지 않는 것을 본다.
    // 바이라인은 이름·평가를 ' · '로 이어 한 줄로 그린다.
    await tester.tap(find.textContaining('이름만 있는 작가'));
    await tester.pumpAndSettle();

    // 앱바와 본문 둘 다 제목을 그리므로 개수는 묻지 않는다 — 묻는 것은
    // "여기 그대로 있는가"와 "작가 페이지로 가지 않았는가"다.
    expect(find.text('달빛 아래'), findsWidgets);              // 그대로 작품 페이지
    expect(find.text('공개된 작품이 없습니다.'), findsNothing); // AuthorScreen 아님
  });

  testWidgets('작가가 안 적은 항목은 제목만 남기지 않는다', (tester) async {
    await tester.pumpWidget(_workScreen(const WorkPage(
      work: CommunityWork(contentId: 'c1', title: '달빛 아래'),
    )));
    await tester.pumpAndSettle();

    expect(find.text('시대'), findsNothing);
    expect(find.text('배경'), findsNothing);
    expect(find.textContaining('평가 없음'), findsOneWidget);
  });

  testWidgets('작품 페이지에 게임 페이로드가 그려지지 않는다', (tester) async {
    // 서버가 `contents_public`만 읽으므로 오지 않지만, 섞여 와도 화면에 닿지 않는
    // 것까지 못을 박는다 — 필드를 하나 더 그리는 순간 이 검사가 깨진다.
    final page = WorkPage.fromJson(const {
      'content_id': 'c1',
      'title': '달빛 아래',
      'era': '현대',
      'context': '비밀 설정문',
      'characters': [{'name': '리나'}],
      'events': [{'id': 'e1'}],
    });
    await tester.pumpWidget(_workScreen(page));
    await tester.pumpAndSettle();

    expect(find.textContaining('비밀 설정문'), findsNothing);
    expect(find.textContaining('리나'), findsNothing);
  });

  test('작품 페이지는 목록 항목과 같은 투영을 읽는다', () {
    // 겹치는 키를 두 번 해석하지 않는다 — 시대·배경만 더 읽는다 (결정 32의 클라이언트판).
    final page = WorkPage.fromJson(const {
      'content_id': 'c1',
      'title': '달빛 아래',
      'author_uid': 'a1',
      'author_nickname': '달빛작가',
      'avg_rating': 4.2,
      'rating_count': 11,
      'era': '현대',
      'background_description': '골목',
      'origin': {'kind': 'fan', 'source_content_id': 'c0'},
    });

    expect(page.work.authorUid, 'a1');
    expect(page.work.authorNickname, '달빛작가');
    expect(page.work.ratingLabel, '★ 4.2 (11명)');
    expect(page.work.isFanWork, isTrue);
    expect(page.era, '현대');
    expect(page.backgroundDescription, '골목');
  });

  test('게임 목록이 만든 사람을 읽는다 — 작가 페이지로 가는 길 하나', () {
    // 커뮤니티 탭 랜딩(작품 목록)이 생기면서 더는 유일한 길이 아니다 — games 목록의
    // 이 길이 여전히 살아 있는지만 확인한다.
    final game = PublicGame.fromJson(const {
      'game_id': 'bg_1',
      'name': '우물고누',
      'version': 1,
      'owner_uid': 'a1',
    });
    expect(game.ownerUid, 'a1');
  });
}
