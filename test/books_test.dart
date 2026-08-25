import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/screens/books_screen.dart';
import 'package:liv_ay_universe/screens/ebook_reader_screen.dart';
import 'package:liv_ay_universe/screens/my_works_screen.dart';
import 'package:liv_ay_universe/services/comics.dart';
import 'package:liv_ay_universe/services/ebooks.dart';
import 'package:liv_ay_universe/services/reels.dart';

import 'support/app.dart';

/// 전자책 — studio 산출물이 universe로 이어지는 첫 연결.
///
/// 세 화면을 본다: 목록(공개된 것만), 읽기(비공개는 존재를 안 새어 나가게), 내 서재
/// (공개 여부 상관없이 전부, 스위치로 켠다).

const book = Ebook(
  contentId: 'book_1', title: '달빛 아래', authorNickname: '달빛작가', chapterCount: 2,
);

Widget _booksScreen(List<Ebook> books) => ProviderScope(
      overrides: [browseEbooksProvider.overrideWith((ref) async => books)],
      child: testApp(Scaffold(body: BooksScreen())),
    );

void main() {
  group('목록', () {
    testWidgets('공개된 전자책을 보여준다', (tester) async {
      await tester.pumpWidget(_booksScreen(const [book]));
      await tester.pumpAndSettle();

      expect(find.text('달빛 아래'), findsOneWidget);
      expect(find.textContaining('달빛작가'), findsOneWidget);
      expect(find.textContaining('2장'), findsOneWidget);
    });

    testWidgets('아무것도 없으면 오류가 아니라 그렇다고 말한다', (tester) async {
      await tester.pumpWidget(_booksScreen(const []));
      await tester.pumpAndSettle();

      expect(find.text('아직 공개된 전자책이 없습니다.'), findsOneWidget);
    });

    testWidgets('책을 누르면 읽기 화면으로 간다', (tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          browseEbooksProvider.overrideWith((ref) async => const [book]),
          ebookProvider('book_1').overrideWith((ref) async => const EbookPage(
                book: book,
                chapters: [EbookChapter(title: '1장', text: '먼 옛날')],
              )),
        ],
        child: testApp(Scaffold(body: BooksScreen())),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('달빛 아래'));
      await tester.pumpAndSettle();

      expect(find.text('먼 옛날'), findsOneWidget);
    });
  });

  group('읽기', () {
    Widget reader(EbookPage page) => ProviderScope(
          overrides: [ebookProvider('book_1').overrideWith((ref) async => page)],
          child: testApp(EbookReaderScreen(contentId: 'book_1')),
        );

    testWidgets('챕터를 순서대로 이어 보여준다', (tester) async {
      await tester.pumpWidget(reader(const EbookPage(
        book: book,
        chapters: [
          EbookChapter(title: '1장', text: '먼저 이야기'),
          EbookChapter(title: '2장', text: '다음 이야기'),
        ],
      )));
      await tester.pumpAndSettle();

      final texts = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).toList();
      expect(texts.indexOf('먼저 이야기'), lessThan(texts.indexOf('다음 이야기')));
    });

    testWidgets('제목 없는 챕터는 제목 자리를 비운다', (tester) async {
      await tester.pumpWidget(reader(const EbookPage(
        book: book, chapters: [EbookChapter(text: '무제 챕터')],
      )));
      await tester.pumpAndSettle();

      expect(find.text('무제 챕터'), findsOneWidget);
      // 빈 문자열로라도 제목 위젯을 그리면 안 된다 — 빈 줄이 남는다.
      expect(find.text(''), findsNothing);
    });

    testWidgets('불러오지 못하면 없다고도 비공개라고도 말하지 않는다', (tester) async {
      // 비공개 책의 존재를 확인시켜 주는 응답은 비공개가 아니다.
      await tester.pumpWidget(ProviderScope(
        overrides: [
          ebookProvider('book_1')
              .overrideWith((ref) => Future<EbookPage>.error(Exception('404'))),
        ],
        child: testApp(EbookReaderScreen(contentId: 'book_1')),
      ));
      await tester.pumpAndSettle();

      expect(find.text('전자책을 불러오지 못했습니다.'), findsOneWidget);
    });
  });

  group('내 발행물 — 전자책 칸', () {
    // 세 칸이 한 화면에 있으므로 나머지 둘도 비워 둔다. 안 그러면 다른 칸이
    // 네트워크를 타고, 여기서 보려는 것과 상관없는 이유로 실패한다.
    Widget myBooks(List<MyBook> books) => ProviderScope(
          overrides: [
            myBooksProvider.overrideWith((ref) async => books),
            myComicsProvider.overrideWith((ref) async => const <MyComic>[]),
            myReelsProvider.overrideWith((ref) async => const <MyReel>[]),
          ],
          child: testApp(const MyWorksScreen()),
        );

    testWidgets('공개 여부 상관없이 전부 보여준다', (tester) async {
      await tester.pumpWidget(myBooks(const [
        MyBook(book: book, isPublic: true),
        MyBook(book: Ebook(contentId: 'book_2', title: '비공개작'), isPublic: false),
      ]));
      await tester.pumpAndSettle();

      expect(find.text('달빛 아래'), findsOneWidget);
      expect(find.text('비공개작'), findsOneWidget);

      final switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
      expect(switches.map((s) => s.value).toList(), [true, false]);
    });

    testWidgets('보낸 책이 없으면 그렇다고 말한다', (tester) async {
      await tester.pumpWidget(myBooks(const []));
      await tester.pumpAndSettle();

      expect(find.text('Studio에서 보낸 전자책이 없습니다.'), findsOneWidget);
    });
  });
}
