import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/screens/author_screen.dart';
import 'package:liv_ay_universe/services/community.dart';
import 'package:liv_ay_universe/services/public_games.dart';

Widget _screen(AuthorPage page) => ProviderScope(
      overrides: [
        authorPageProvider('a1').overrideWith((ref) async => page),
      ],
      child: const MaterialApp(home: AuthorScreen(authorUid: 'a1')),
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

  test('게임 목록이 만든 사람을 읽는다 — 작가 페이지로 가는 유일한 진입점', () {
    final game = PublicGame.fromJson(const {
      'game_id': 'bg_1',
      'name': '우물고누',
      'version': 1,
      'owner_uid': 'a1',
    });
    expect(game.ownerUid, 'a1');
  });
}
