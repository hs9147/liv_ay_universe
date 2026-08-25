import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/screens/my_works_screen.dart';
import 'package:liv_ay_universe/services/comics.dart';
import 'package:liv_ay_universe/services/ebooks.dart';
import 'package:liv_ay_universe/services/reels.dart';

import 'support/app.dart';

/// 내 발행물 — **공개 스위치가 세 축 모두에 있는가.**
///
/// 서버에는 웹툰·쇼츠의 공개 전환 API가 있었는데 앱에 켤 자리가 없었다. 그동안
/// 작가가 낸 웹툰·쇼츠는 발행은 됐지만 **아무도 볼 수 없었다** — 어디서도 실패가
/// 나지 않는 종류라, 여기서 세 칸을 다 본다.

const comic = MyComic(
  comic: Comic(contentId: 'comic_1', title: '달빛 웹툰', pageCount: 12),
  isPublic: false,
);

const reel = MyReel(
  reel: Reel(contentId: 'reel_1', title: '달빛 쇼츠', declaredDurationSeconds: 12.4),
  isPublic: true,
);

Widget _screen({
  List<MyBook> books = const [],
  List<MyComic> comics = const [],
  List<MyReel> reels = const [],
}) =>
    ProviderScope(
      overrides: [
        myBooksProvider.overrideWith((ref) async => books),
        myComicsProvider.overrideWith((ref) async => comics),
        myReelsProvider.overrideWith((ref) async => reels),
      ],
      child: testApp(const MyWorksScreen()),
    );

void main() {
  testWidgets('세 축이 모두 칸을 갖는다', (tester) async {
    // 하나라도 빠지면 그 축은 발행돼도 켤 방법이 없다.
    await tester.pumpWidget(_screen());
    await tester.pumpAndSettle();

    expect(find.text('전자책'), findsOneWidget);
    expect(find.text('웹툰'), findsOneWidget);
    expect(find.text('쇼츠'), findsOneWidget);
  });

  testWidgets('웹툰 칸에 공개 스위치가 있다', (tester) async {
    await tester.pumpWidget(_screen(comics: const [comic]));
    await tester.pumpAndSettle();
    await tester.tap(find.text('웹툰'));
    await tester.pumpAndSettle();

    expect(find.text('달빛 웹툰'), findsOneWidget);
    expect(find.textContaining('12장'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
  });

  testWidgets('쇼츠 칸에 공개 스위치가 있다', (tester) async {
    await tester.pumpWidget(_screen(reels: const [reel]));
    await tester.pumpAndSettle();
    await tester.tap(find.text('쇼츠'));
    await tester.pumpAndSettle();

    expect(find.text('달빛 쇼츠'), findsOneWidget);
    // 길이는 신고값이라 어림잡는 말로 적는다.
    expect(find.textContaining('약 12초'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
  });

  testWidgets('비어 있는 칸은 오류가 아니라 그렇다고 말한다', (tester) async {
    await tester.pumpWidget(_screen());
    await tester.pumpAndSettle();
    await tester.tap(find.text('쇼츠'));
    await tester.pumpAndSettle();

    expect(find.text('Studio에서 보낸 쇼츠가 없습니다.'), findsOneWidget);
  });

  testWidgets('공개 여부와 상관없이 전부 보인다', (tester) async {
    // 스위치를 켤 자리이지, 이미 공개된 것만 보여 주는 자리가 아니다.
    await tester.pumpWidget(_screen(comics: const [
      comic,
      MyComic(comic: Comic(contentId: 'comic_2', title: '공개작'), isPublic: true),
    ]));
    await tester.pumpAndSettle();
    await tester.tap(find.text('웹툰'));
    await tester.pumpAndSettle();

    expect(find.text('달빛 웹툰'), findsOneWidget);
    expect(find.text('공개작'), findsOneWidget);
    expect(
      tester.widgetList<Switch>(find.byType(Switch)).map((s) => s.value).toList(),
      [false, true],
    );
  });
}
