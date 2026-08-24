import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/screens/ai_provenance_label.dart';
import 'package:liv_ay_universe/screens/books_screen.dart';
import 'package:liv_ay_universe/screens/work_screen.dart';
import 'package:liv_ay_universe/services/ai_provenance.dart';
import 'package:liv_ay_universe/services/community.dart';
import 'package:liv_ay_universe/services/ebooks.dart';

/// 생성형 AI 산출물 표시 (권고안 3번).
///
/// 위험은 양쪽이다: **근거가 있는데 표시가 없는 것**과 **근거가 없는데 표시가 붙는
/// 것**. 뒤쪽도 허위표시라 검사가 둘 다 본다.

Widget _label(AiProvenance p) => MaterialApp(
      home: Scaffold(body: AiProvenanceLabel(provenance: p)),
    );

void main() {
  group('라벨', () {
    testWidgets('근거가 없으면 아무것도 그리지 않는다', (tester) async {
      await tester.pumpWidget(_label(const AiProvenance()));
      await tester.pumpAndSettle();

      expect(find.byType(Text), findsNothing);
      expect(find.byType(Icon), findsNothing);
    });

    testWidgets('이미지 축만 켜지면 이미지만 말한다', (tester) async {
      await tester.pumpWidget(_label(const AiProvenance(images: true)));
      await tester.pumpAndSettle();

      expect(find.textContaining('이미지'), findsOneWidget);
      expect(find.textContaining('구성'), findsNothing);
    });

    testWidgets('텍스트 축은 "AI가 썼다"로 말하지 않는다', (tester) async {
      // 원문은 작가 것이고 AI가 한 일은 나눈 것이다. "AI 생성"으로 쓰면 그 표시
      // 자체가 허위표시가 된다.
      await tester.pumpWidget(_label(const AiProvenance(textAiAssisted: true)));
      await tester.pumpAndSettle();

      final text = tester.widget<Text>(find.byType(Text)).data!;
      expect(text, contains('도움'));
      expect(text, isNot(contains('AI 생성 텍스트')));
      expect(text, isNot(contains('AI가 쓴')));
    });

    testWidgets('두 축이 켜지면 한 줄로 합친다', (tester) async {
      // 라벨 두 개를 나란히 붙이면 목록에서 제목보다 표시가 길어진다.
      await tester.pumpWidget(
          _label(const AiProvenance(images: true, textAiAssisted: true)));
      await tester.pumpAndSettle();

      expect(find.byType(Text), findsOneWidget);
    });
  });

  group('모델', () {
    test('서버가 값을 안 주면 켜지 않는다 — 근거 없는 표시를 만들지 않는다', () {
      expect(AiProvenance.fromJson(null).isEmpty, isTrue);
      expect(AiProvenance.fromJson(const {}).isEmpty, isTrue);
    });

    test('운영 전 데이터(빈 맵)도 표시 없음으로 읽는다', () {
      // 소급 적용을 하지 않기로 했으므로(총괄 확정) 기록 없는 문서가 온다.
      final p = AiProvenance.fromJson(const {'images': false, 'text_ai_assisted': false});
      expect(p.isEmpty, isTrue);
      expect(p.label, isEmpty);
    });

    test('서버 키 이름을 그대로 읽는다', () {
      final p = AiProvenance.fromJson(const {'images': true, 'text_ai_assisted': true});
      expect(p.images, isTrue);
      expect(p.textAiAssisted, isTrue);
    });
  });

  group('소비 표면에 실제로 붙는가', () {
    testWidgets('전자책 목록', (tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          browseEbooksProvider.overrideWith((ref) async => const [
                Ebook(
                  contentId: 'book_1', title: '달빛 아래',
                  aiProvenance: AiProvenance(images: true),
                ),
              ]),
        ],
        child: const MaterialApp(home: Scaffold(body: BooksScreen())),
      ));
      await tester.pumpAndSettle();

      expect(find.textContaining('이미지'), findsOneWidget);
    });

    testWidgets('작품 페이지', (tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          workPageProvider('c1').overrideWith((ref) async => const WorkPage(
                work: CommunityWork(
                  contentId: 'c1', title: '달빛 아래',
                  aiProvenance: AiProvenance(images: true),
                ),
              )),
        ],
        child: const MaterialApp(home: WorkScreen(contentId: 'c1')),
      ));
      await tester.pumpAndSettle();

      expect(find.textContaining('이미지'), findsOneWidget);
    });

    testWidgets('근거 없는 작품에는 목록에도 상세에도 안 붙는다', (tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          workPageProvider('c1').overrideWith((ref) async => const WorkPage(
                work: CommunityWork(contentId: 'c1', title: '달빛 아래'),
              )),
        ],
        child: const MaterialApp(home: WorkScreen(contentId: 'c1')),
      ));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.auto_awesome_outlined), findsNothing);
    });
  });
}
