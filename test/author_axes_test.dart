import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/screens/author_screen.dart';
import 'package:liv_ay_universe/services/comics.dart';
import 'package:liv_ay_universe/services/comments.dart';
import 'package:liv_ay_universe/services/community.dart';
import 'package:liv_ay_universe/services/ebooks.dart';
import 'package:liv_ay_universe/services/reels.dart';

import 'support/app.dart';

/// 작가 페이지는 **네 축을 다 보여준다** (총괄 확정 2026-08).
///
/// 전에는 VN만 보였다. 작가가 전자책·웹툰·쇼츠를 공개해도 자기 페이지에는 안
/// 나왔고, 독자가 작가를 눌러 들어가면 그 작가가 낸 것의 일부만 봤다 — 페이지는
/// 멀쩡히 뜨고 목록만 짧다.
///
/// **없는 축은 아예 안 그린다.** 빈 제목만 남기면 안 낸 것을 "낼 예정"처럼 보이게 한다.

const uid = 'author1';

Widget _screen(AuthorPage page) => ProviderScope(
      overrides: [
        authorPageProvider(uid).overrideWith((ref) async => page),
        commentsProvider(authorTarget(uid))
            .overrideWith((ref) async => const CommentThread(enabled: false)),
      ],
      child: testApp(const AuthorScreen(authorUid: uid)),
    );

void main() {
  testWidgets('네 축이 다 있으면 넷 다 보인다', (tester) async {
    await tester.pumpWidget(_screen(const AuthorPage(
      authorUid: uid,
      nickname: '달빛작가',
      ebooks: [Ebook(contentId: 'b1', title: '달빛 책', chapterCount: 2)],
      comics: [Comic(contentId: 'c1', title: '달빛 웹툰', pageCount: 5)],
      reels: [Reel(contentId: 'r1', title: '달빛 쇼츠')],
    )));
    await tester.pumpAndSettle();

    expect(find.text('달빛 책'), findsOneWidget);
    expect(find.text('달빛 웹툰'), findsOneWidget);
    expect(find.text('달빛 쇼츠'), findsOneWidget);
  });

  testWidgets('축 제목이 붙는다 — 무엇을 여는지 알고 누른다', (tester) async {
    await tester.pumpWidget(_screen(const AuthorPage(
      authorUid: uid,
      comics: [Comic(contentId: 'c1', title: '달빛 웹툰', pageCount: 5)],
    )));
    await tester.pumpAndSettle();

    expect(find.text('웹툰'), findsOneWidget);
    expect(find.textContaining('5장'), findsOneWidget);
  });

  testWidgets('없는 축은 제목도 안 그린다', (tester) async {
    // 빈 제목만 남기면 작가가 안 낸 것을 "낼 예정"처럼 보이게 한다.
    await tester.pumpWidget(_screen(const AuthorPage(
      authorUid: uid,
      ebooks: [Ebook(contentId: 'b1', title: '달빛 책')],
    )));
    await tester.pumpAndSettle();

    expect(find.text('전자책'), findsOneWidget);
    expect(find.text('웹툰'), findsNothing);
    expect(find.text('쇼츠'), findsNothing);
  });

  testWidgets('VN이 없어도 다른 축이 있으면 비어 있다고 하지 않는다', (tester) async {
    // 웹툰만 낸 작가에게 "공개된 작품이 없습니다"라고 말하면 그건 틀린 말이다.
    await tester.pumpWidget(_screen(const AuthorPage(
      authorUid: uid,
      comics: [Comic(contentId: 'c1', title: '달빛 웹툰')],
    )));
    await tester.pumpAndSettle();

    expect(find.text('공개된 작품이 없습니다.'), findsNothing);
    expect(find.text('달빛 웹툰'), findsOneWidget);
  });

  testWidgets('정말 아무것도 없으면 그렇다고 말한다', (tester) async {
    await tester.pumpWidget(_screen(const AuthorPage(authorUid: uid)));
    await tester.pumpAndSettle();

    expect(find.text('공개된 작품이 없습니다.'), findsOneWidget);
  });
}
