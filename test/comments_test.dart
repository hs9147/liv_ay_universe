import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/screens/comment_section.dart';
import 'package:liv_ay_universe/screens/work_screen.dart';
import 'package:liv_ay_universe/services/comments.dart';
import 'package:liv_ay_universe/services/community.dart';

/// 덧글 — **작가가 켠 표면에서만.**
///
/// 이 화면의 위험은 "덧글이 안 보인다"가 아니라 닫아 둔 표면이 열려 보이는 것이고,
/// 그 다음이 **꺼짐과 빈 것을 같게 그리는 것**이다. 검사도 거기 몰려 있다.

const _target = (type: 'work', id: 'c1');

const _comment = Comment(
  commentId: 'cm_1',
  authorUid: 'reader1',
  authorNickname: '읽는사람',
  body: '재밌게 봤습니다',
);

Widget _section(CommentThread thread, {String ownerUid = 'author1'}) => ProviderScope(
      overrides: [
        commentsProvider(_target).overrideWith((ref) async => thread),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: CommentSection(target: _target, ownerUid: ownerUid),
        ),
      ),
    );

void main() {
  testWidgets('작가가 닫아 둔 표면에는 아무것도 그리지 않는다', (tester) async {
    // 빈 목록이나 "덧글이 없습니다"를 그리면 닫아 둔 것이 열려 있는데 비어 보인다.
    await tester.pumpWidget(_section(const CommentThread(enabled: false)));
    await tester.pumpAndSettle();

    expect(find.text('덧글'), findsNothing);
    expect(find.text('아직 덧글이 없습니다.'), findsNothing);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('켠 표면은 비어 있어도 입력칸이 있다', (tester) async {
    await tester.pumpWidget(_section(const CommentThread(enabled: true)));
    await tester.pumpAndSettle();

    expect(find.text('덧글'), findsOneWidget);
    expect(find.text('아직 덧글이 없습니다.'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('쓴 사람과 내용을 보인다', (tester) async {
    await tester.pumpWidget(
        _section(const CommentThread(enabled: true, comments: [_comment])));
    await tester.pumpAndSettle();

    expect(find.text('읽는사람'), findsOneWidget);
    expect(find.text('재밌게 봤습니다'), findsOneWidget);
  });

  testWidgets('닉네임이 없어도 누가 썼는지 자리가 빈 채로 남지 않는다', (tester) async {
    await tester.pumpWidget(_section(const CommentThread(
      enabled: true,
      comments: [Comment(commentId: 'cm_2', authorUid: 'x', body: '이름 없이')],
    )));
    await tester.pumpAndSettle();

    expect(find.text('이름 없음'), findsOneWidget);
  });

  testWidgets('로그인하지 않았으면 지우기 버튼이 없다', (tester) async {
    // 지울 수 있는지는 서버가 정하지만, 못 할 일에 버튼을 주지도 않는다.
    // (테스트 환경에는 Firebase가 없어 authUserProvider가 null을 준다 — 비로그인.)
    await tester.pumpWidget(
        _section(const CommentThread(enabled: true, comments: [_comment])));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.delete_outline), findsNothing);
  });

  testWidgets('덧글을 못 불러와도 작품 페이지가 오류 화면이 되지 않는다', (tester) async {
    // 덧글은 페이지의 곁가지다. 이것 때문에 작품이 안 보이면 안 된다.
    //
    // 검사하는 것은 **화면에 보이는 것**이다: 덧글이 풀리지 않은 동안(로딩이든 실패든)
    // 덧글 자리는 비어 있고 작품은 그대로 읽힌다. riverpod 3은 override로 실패시킨
    // provider를 `AsyncError`가 아니라 오류를 실은 `AsyncLoading`으로 두기 때문에,
    // 이 검사로 `error:` 갈래 자체를 짚었다고 말할 수는 없다 — 둘 다 같은 빈 자리로
    // 그리는 것이 지금 코드이고, 검사는 그 사실만 붙든다.
    await tester.pumpWidget(ProviderScope(
      overrides: [
        workPageProvider('c1').overrideWith((ref) async => const WorkPage(
              work: CommunityWork(contentId: 'c1', title: '달빛 아래'),
            )),
        commentsProvider(workTarget('c1'))
            .overrideWith((ref) => Future<CommentThread>.error(Exception('네트워크'))),
      ],
      child: const MaterialApp(home: WorkScreen(contentId: 'c1')),
    ));
    await tester.pumpAndSettle();

    expect(find.text('달빛 아래'), findsWidgets);
    expect(find.text('작품을 불러오지 못했습니다.'), findsNothing);
    // 덧글 자리는 조용히 비운다. 작품을 읽으러 온 사람에게 자기가 하지도 않은 일의
    // 실패를 알릴 이유가 없다.
    expect(find.textContaining('덧글'), findsNothing);
    expect(find.byType(TextField), findsNothing);
  });

  test('표면 키는 값이 같으면 같다 — provider family가 이것에 기댄다', () {
    // 키가 매번 다른 객체면 화면이 그릴 때마다 새 요청이 나간다.
    expect(workTarget('c1'), equals(workTarget('c1')));
    expect(authorTarget('a1'), equals(authorTarget('a1')));
    // 같은 id라도 표면이 다르면 다른 키다 — 작가 페이지 덧글이 작품에 뜨면 안 된다.
    expect(authorTarget('x'), isNot(workTarget('x')));
  });

  test('서버가 enabled를 안 주면 꺼진 것으로 본다', () {
    // 안전 기본값은 서버와 같은 방향이어야 한다.
    expect(CommentThread.fromJson(const {}).enabled, isFalse);
    expect(CommentThread.fromJson(const {'comments': []}).enabled, isFalse);
  });

  test('설정도 없으면 둘 다 꺼짐', () {
    final settings = CommentSettings.fromJson(const {});
    expect(settings.authorPage, isFalse);
    expect(settings.workPages, isFalse);
  });
}
