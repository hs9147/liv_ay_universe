import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/screens/community_landing_screen.dart';
import 'package:liv_ay_universe/services/community.dart';

/// 커뮤니티 탭 랜딩 — 작가 지정 없이 작품을 최신순으로 본다.
///
/// 이 탭은 지금까지 자리표시자였다. 검사도 그 사실 하나를 못 박는다: 실제 데이터가
/// 오면 그린다, 없으면 없다고 말한다, 눌러 넘어간다 — 세 가지뿐이다.

Widget _screen(List<CommunityWork> works) => ProviderScope(
      overrides: [
        browseWorksProvider.overrideWith((ref) async => works),
      ],
      child: const MaterialApp(home: Scaffold(body: CommunityScreen())),
    );

void main() {
  testWidgets('공개된 작품을 목록으로 그린다', (tester) async {
    await tester.pumpWidget(_screen(const [
      CommunityWork(contentId: 'c1', title: '달빛 아래', avgRating: 4.2, ratingCount: 11),
      CommunityWork(contentId: 'c2', title: '별빛 아래'),
    ]));
    await tester.pumpAndSettle();

    expect(find.text('달빛 아래'), findsOneWidget);
    expect(find.text('별빛 아래'), findsOneWidget);
  });

  testWidgets('아직 아무것도 없으면 오류가 아니라 그렇다고 말한다', (tester) async {
    await tester.pumpWidget(_screen(const []));
    await tester.pumpAndSettle();

    expect(find.text('아직 공개된 작품이 없습니다.'), findsOneWidget);
  });

  testWidgets('작품을 누르면 작품 페이지로 간다', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        browseWorksProvider.overrideWith(
            (ref) async => const [CommunityWork(contentId: 'c1', title: '달빛 아래')]),
        workPageProvider('c1').overrideWith((ref) async => const WorkPage(
              work: CommunityWork(contentId: 'c1', title: '달빛 아래', synopsis: '어느 밤'),
            )),
      ],
      child: const MaterialApp(home: Scaffold(body: CommunityScreen())),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('달빛 아래'));
    await tester.pumpAndSettle();

    expect(find.text('어느 밤'), findsOneWidget);
  });

  testWidgets('불러오지 못하면 다시 시도할 자리를 준다', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        browseWorksProvider
            .overrideWith((ref) => Future<List<CommunityWork>>.error(Exception('네트워크'))),
      ],
      child: const MaterialApp(home: Scaffold(body: CommunityScreen())),
    ));
    await tester.pumpAndSettle();

    expect(find.text('목록을 불러오지 못했습니다.'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);
  });
}
