import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/l10n/app_localizations.dart';
import 'package:liv_ay_universe/screens/books_screen.dart';
import 'package:liv_ay_universe/screens/content_notice.dart';
import 'package:liv_ay_universe/screens/work_screen.dart';
import 'package:liv_ay_universe/services/ai_provenance.dart';
import 'package:liv_ay_universe/services/community.dart';
import 'package:liv_ay_universe/services/ebooks.dart';

import 'support/app.dart';

/// 콘텐츠 고지 — 허구 표기와 생성형 AI 표기.
///
/// 위험은 양쪽이다: **근거가 있는데 표시가 없는 것**과 **근거가 없는데 표시가 붙는
/// 것**. 뒤쪽도 허위표시라 검사가 둘 다 본다. 두 표기는 성격이 달라서 거는 조건도
/// 다르다 — 허구는 조건 없이, AI는 근거가 있을 때만.

Widget _notice(AiProvenance p, {bool dense = false, Locale? locale}) => testApp(
      Scaffold(body: ContentNotice(provenance: p, dense: dense)),
      locale: locale ?? const Locale('ko'),
    );

String _text(WidgetTester tester) => tester.widget<Text>(find.byType(Text)).data!;

void main() {
  group('목록 줄 (dense) — AI 축만', () {
    testWidgets('AI 근거가 없으면 아무것도 그리지 않는다', (tester) async {
      await tester.pumpWidget(_notice(const AiProvenance(), dense: true));
      await tester.pumpAndSettle();

      expect(find.byType(Text), findsNothing);
      expect(find.byType(Icon), findsNothing);
    });

    testWidgets('허구 고지는 목록에 넣지 않는다', (tester) async {
      // 모든 행이 같은 말을 달면 그 줄은 아무것도 구별해 주지 못하면서 제목
      // 밑자리만 먹는다. 허구 고지는 사람이 실제로 읽는 자리에서 말한다.
      await tester.pumpWidget(_notice(const AiProvenance(images: true), dense: true));
      await tester.pumpAndSettle();

      expect(_text(tester), isNot(contains('허구')));
      expect(_text(tester), contains('이미지'));
    });
  });

  group('상세·열람 문장 — 허구부터', () {
    testWidgets('AI 근거가 없어도 허구 고지는 붙는다', (tester) async {
      // 허구 고지를 AI 근거에 걸면, 손으로 다 만든 작품에서 고지가 통째로
      // 사라진다. 늘 붙어야 하는 쪽이 조건부가 되는 것은 뒤집힌 것이다.
      await tester.pumpWidget(_notice(const AiProvenance()));
      await tester.pumpAndSettle();

      expect(_text(tester), contains('허구'));
      expect(_text(tester), isNot(contains('AI')));
    });

    testWidgets('이미지 축은 "AI로 생성한"이라고 그대로 쓴다', (tester) async {
      await tester.pumpWidget(_notice(const AiProvenance(images: true)));
      await tester.pumpAndSettle();

      expect(_text(tester), contains('허구'));
      expect(_text(tester), contains('AI로 생성한 이미지'));
      expect(_text(tester), isNot(contains('본문')));
    });
  });

  group('근거', () {
    test('서버가 값을 안 주면 켜지 않는다 — 근거 없는 AI 표시를 만들지 않는다', () {
      expect(AiProvenance.fromJson(null).isEmpty, isTrue);
      expect(AiProvenance.fromJson(const {}).isEmpty, isTrue);
    });

    test('운영 전 데이터(빈 맵)도 AI 표시 없음으로 읽는다', () {
      // 소급 적용을 하지 않기로 했으므로(총괄 확정) 기록 없는 문서가 온다.
      final p = AiProvenance.fromJson(const {'images': false, 'text_ai_assisted': false});
      expect(p.isEmpty, isTrue);
    });

    test('서버 키 이름을 그대로 읽는다', () {
      expect(AiProvenance.fromJson(const {'images': true}).images, isTrue);
    });

    test('텍스트 축은 서버가 보내도 근거로 담지 않는다', () {
      // 서버는 `text_ai_assisted`를 계속 기록하지만 그건 내부 기록이다(총괄 확정).
      // 원문은 작가 것이고 AI가 한 일은 나눈 것이라 알릴 생성물이 아니다.
      expect(AiProvenance.fromJson(const {'text_ai_assisted': true}).isEmpty, isTrue);
    });
  });

  group('언어', () {
    testWidgets('영어 기기는 영어 문장을 본다', (tester) async {
      await tester.pumpWidget(
          _notice(const AiProvenance(images: true), locale: const Locale('en')));
      await tester.pumpAndSettle();

      expect(_text(tester), 'This is a work of fiction and includes AI-generated images.');
    });

    testWidgets('일본어에는 일본어 고지가 나온다', (tester) async {
      // 예전에는 여기가 "지원하지 않는 언어는 한국어로 떨어진다"였다. 이제 네 언어
      // 문구가 다 있으므로, 일본어 기기가 한국어 고지를 보면 그것이 결함이다.
      await tester.pumpWidget(
          _notice(const AiProvenance(images: true), locale: const Locale('ja')));
      await tester.pumpAndSettle();

      expect(_text(tester), contains('AIで生成した画像'));
    });

    testWidgets('지원하지 않는 언어는 한국어로 떨어진다', (tester) async {
      // 지원 목록의 첫 번째가 기본값이다.
      await tester.pumpWidget(
          _notice(const AiProvenance(images: true), locale: const Locale('fr')));
      await tester.pumpAndSettle();

      expect(_text(tester), contains('AI로 생성한 이미지'));
    });

    test('두 언어가 같은 것을 말한다', () {
      // 한쪽만 고치면 같은 작품이 언어에 따라 다른 것을 주장하게 된다.
      final ko = AppLocalizations(const Locale('ko'));
      final en = AppLocalizations(const Locale('en'));

      expect(en.contentNoticeFiction, 'This is a work of fiction.');
      expect(en.contentNoticeFiction, isNot(contains('AI')));
      expect(ko.contentNoticeFiction, isNot(contains('AI')));

      expect(en.contentNoticeFictionWithAiImages, contains('fiction'));
      expect(en.contentNoticeFictionWithAiImages, contains('AI-generated images'));
      expect(ko.contentNoticeFictionWithAiImages, contains('허구'));

      // 목록 줄은 양쪽 다 허구를 달지 않는다.
      expect(en.contentNoticeAiImagesShort, isNot(contains('fiction')));
      expect(ko.contentNoticeAiImagesShort, isNot(contains('허구')));
    });

    test('영어 사전에 빠진 고지 키가 없다', () {
      // 키가 빠지면 `_t`가 조용히 한국어로 떨어진다 — 영어 사용자가 한국어 고지를
      // 보고, 아무 데서도 실패하지 않는다.
      final ko = AppLocalizations(const Locale('ko'));
      final en = AppLocalizations(const Locale('en'));

      for (final pair in [
        (ko.contentNoticeFiction, en.contentNoticeFiction),
        (ko.contentNoticeFictionWithAiImages, en.contentNoticeFictionWithAiImages),
        (ko.contentNoticeAiImagesShort, en.contentNoticeAiImagesShort),
      ]) {
        expect(pair.$2, isNot(pair.$1));
      }
    });
  });

  group('소비 표면에 실제로 붙는가', () {
    testWidgets('전자책 목록 — AI 축', (tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          browseEbooksProvider.overrideWith((ref) async => const [
                Ebook(
                  contentId: 'book_1', title: '달빛 아래',
                  aiProvenance: AiProvenance(images: true),
                ),
              ]),
        ],
        child: testApp(Scaffold(body: const BooksScreen())),
      ));
      await tester.pumpAndSettle();

      expect(find.textContaining('이미지'), findsOneWidget);
      expect(find.textContaining('허구'), findsNothing);
    });

    testWidgets('작품 페이지 — 허구 + AI', (tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          workPageProvider('c1').overrideWith((ref) async => const WorkPage(
                work: CommunityWork(
                  contentId: 'c1', title: '달빛 아래',
                  aiProvenance: AiProvenance(images: true),
                ),
              )),
        ],
        child: testApp(const WorkScreen(contentId: 'c1')),
      ));
      await tester.pumpAndSettle();

      expect(find.textContaining('AI로 생성한 이미지'), findsOneWidget);
    });

    testWidgets('AI 근거가 없는 작품도 작품 페이지에는 허구 고지가 뜬다', (tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          workPageProvider('c1').overrideWith((ref) async => const WorkPage(
                work: CommunityWork(contentId: 'c1', title: '달빛 아래'),
              )),
        ],
        child: testApp(const WorkScreen(contentId: 'c1')),
      ));
      await tester.pumpAndSettle();

      expect(find.textContaining('허구'), findsOneWidget);
      expect(find.textContaining('AI'), findsNothing);
    });
  });
}
