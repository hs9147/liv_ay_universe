import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/l10n/app_localizations.dart';
import 'package:liv_ay_universe/screens/books_screen.dart';
import 'package:liv_ay_universe/screens/comic_reader_screen.dart';
import 'package:liv_ay_universe/screens/reels_screen.dart';
import 'package:liv_ay_universe/services/comics.dart';
import 'package:liv_ay_universe/services/ebooks.dart';
import 'package:liv_ay_universe/services/reels.dart';

import 'support/app.dart';

/// 웹툰·쇼츠 — studio가 발행한 것을 **처음으로 볼 수 있게 된 자리**.
///
/// 그 전까지 두 축은 발행만 되고 읽는 길이 없었다. 화면이 붙었으니 여기서 보는 것은
/// "무엇이 어떻게 보이는가"다 — 특히 **작가가 고른 값이 화면을 바꾸는가**(웹툰의
/// 레이아웃), 그리고 **신고값을 잰 값처럼 말하지 않는가**(쇼츠의 길이).

const comic = Comic(
  contentId: 'comic_1', title: '달빛 웹툰', authorNickname: '달빛작가',
  layout: 'webtoon', pageCount: 3,
);

const reel = Reel(
  contentId: 'reel_1', title: '달빛 쇼츠', authorNickname: '달빛작가',
  videoUrl: 'https://cdn.test/v.mp4', declaredDurationSeconds: 12.4,
);

Widget _books(List<Comic> comics) => ProviderScope(
      overrides: [
        // 전자책 탭이 네트워크를 타지 않게 비워 둔다 — 여기서 보는 것은 웹툰이다.
        browseEbooksProvider.overrideWith((ref) async => const <Ebook>[]),
        browseComicsProvider.overrideWith((ref) async => comics),
      ],
      child: testApp(const Scaffold(body: BooksScreen())),
    );

Widget _reels(List<Reel> reels) => ProviderScope(
      overrides: [browseReelsProvider.overrideWith((ref) async => reels)],
      child: testApp(const Scaffold(body: ReelsScreen())),
    );

void main() {
  group('books 탭 — 전자책과 웹툰이 나란히', () {
    testWidgets('두 서가가 따로 있다', (tester) async {
      // 한 목록으로 섞으면 무엇을 여는지 눌러 봐야 알게 된다.
      await tester.pumpWidget(_books(const [comic]));
      await tester.pumpAndSettle();

      expect(find.text('전자책'), findsOneWidget);
      expect(find.text('웹툰'), findsOneWidget);
    });

    testWidgets('웹툰 탭이 공개된 웹툰을 보여준다', (tester) async {
      await tester.pumpWidget(_books(const [comic]));
      await tester.pumpAndSettle();
      await tester.tap(find.text('웹툰'));
      await tester.pumpAndSettle();

      expect(find.text('달빛 웹툰'), findsOneWidget);
      expect(find.textContaining('3장'), findsOneWidget);
    });

    testWidgets('아무것도 없으면 오류가 아니라 그렇다고 말한다', (tester) async {
      await tester.pumpWidget(_books(const []));
      await tester.pumpAndSettle();
      await tester.tap(find.text('웹툰'));
      await tester.pumpAndSettle();

      expect(find.text('아직 공개된 웹툰이 없습니다.'), findsOneWidget);
    });
  });

  group('웹툰 읽기 — 작가가 고른 방식대로', () {
    Widget reader(String layout) => ProviderScope(
          overrides: [
            comicProvider('comic_1').overrideWith((ref) async => ComicPage(
                  comic: Comic(
                    contentId: 'comic_1', title: '달빛 웹툰', layout: layout,
                    pageCount: 2,
                  ),
                  pages: const ['https://cdn.test/p1.webp', 'https://cdn.test/p2.webp'],
                )),
          ],
          child: testApp(const ComicReaderScreen(contentId: 'comic_1')),
        );

    // 페이지 이미지는 자리표시자 동그라미가 계속 돌아 `pumpAndSettle`이 끝나지
    // 않는다(네트워크가 없는 검사 환경). 여기서 보는 것은 이미지가 아니라
    // **어느 방식으로 배치했는가**라, 한 프레임만 그리면 충분하다.
    testWidgets('webtoon은 세로로 이어 본다', (tester) async {
      await tester.pumpWidget(reader('webtoon'));
      await tester.pump();

      expect(find.byType(ListView), findsOneWidget);
      expect(find.byType(PageView), findsNothing);
    });

    testWidgets('comics는 한 장씩 넘긴다', (tester) async {
      // 이 값을 안 보면 작가가 고른 의미가 사라진다 — 둘이 같은 화면이 된다.
      await tester.pumpWidget(reader('comics'));
      await tester.pump();

      expect(find.byType(PageView), findsOneWidget);
    });
  });

  group('reels 탭', () {
    testWidgets('공개된 쇼츠를 보여준다', (tester) async {
      await tester.pumpWidget(_reels(const [reel]));
      await tester.pumpAndSettle();

      expect(find.text('달빛 쇼츠'), findsOneWidget);
    });

    testWidgets('아무것도 없으면 오류가 아니라 그렇다고 말한다', (tester) async {
      await tester.pumpWidget(_reels(const []));
      await tester.pumpAndSettle();

      expect(find.text('아직 공개된 쇼츠가 없습니다.'), findsOneWidget);
    });

    test('길이는 신고값이라 어림잡는 말로 쓴다', () {
      // 서버가 파일을 디코딩하지 않아 확인할 수 없는 값이다(업로드 스키마 v1 §4).
      // 잰 값처럼 "12.4초"라고 적으면 화면이 확인하지 않은 것을 확인한 척한다.
      // **네 언어 모두** 어림잡는 말이어야 한다 — 한 언어만 단정하면 그 언어
      // 사용자에게만 화면이 거짓말을 한다.
      for (final code in ['ko', 'en', 'ja', 'zh']) {
        final l10n = AppLocalizations(Locale(code));
        expect(reelLine(reel, l10n), contains('12'));
        expect(reelLine(reel, l10n), isNot(contains('12.4')));
      }
      expect(reelLine(reel, AppLocalizations(const Locale('ko'))),
          contains('약 12초'));
      expect(reelLine(reel, AppLocalizations(const Locale('en'))),
          contains('about 12s'));
    });

    test('길이를 안 밝힌 쇼츠는 그 자리를 비운다', () {
      const noDuration = Reel(contentId: 'reel_2', title: '무제', authorNickname: '작가');

      expect(reelLine(noDuration, AppLocalizations(const Locale('ko'))), '작가');
    });
  });
}
