import 'package:flutter/foundation.dart' show SynchronousFuture;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// universe의 지역화 계층 (총괄 확정 2026-08 — 다국어 지원 대비).
///
/// **frontend와 같은 모양이다**(`liv_ay_frontend/lib/l10n/app_localizations.dart`).
/// 두 앱을 오가는 사람이 두 가지 방식을 배우지 않도록 맞췄다. 지원 언어는 지금
/// ko·en 둘뿐이다 — frontend는 ja·zh도 지원하지만 여기엔 그 문구가 없고, 없는
/// 언어를 목록에만 올리면 그 언어 사용자는 빈 화면 대신 **한국어를 영어인 줄 알고**
/// 보게 된다.
///
/// **아직 이 계층에 들어온 것은 콘텐츠 고지뿐이다.** 나머지 화면 문자열은 한국어로
/// 박혀 있다 — 옮기려면 영어 문안이 있어야 하고 그건 확정된 것이 없다. 계층은
/// 여기 있으니 문안이 오는 대로 키를 늘리면 된다.
class AppLocalizations {
  AppLocalizations(this.locale);

  final Locale locale;

  static AppLocalizations of(BuildContext context) =>
      Localizations.of<AppLocalizations>(context, AppLocalizations)!;

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = [
    _AppLocalizationsDelegate(),
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];

  /// 첫 번째가 기본값이다 — 맞는 언어가 없으면 Flutter가 이걸 고른다.
  // frontend와 같은 넷이다. 하나라도 빠지면 그 언어 기기에서 **두 앱이 서로 다른
  // 언어로 뜬다** — 같은 사용자, 같은 기기, 같은 플랫폼인데.
  static const List<Locale> supportedLocales = [
    Locale('ko'),
    Locale('en'),
    Locale('ja'),
    Locale('zh'),
  ];

  /// 검사 전용 — 네 언어가 같은 키를 갖는지 대조한다. 키가 빠진 언어는 `_t`가
  /// 조용히 한국어로 떨구므로, 밖에서 볼 방법이 이것뿐이다.
  @visibleForTesting
  static Map<String, Map<String, String>> get table => _l;

  String _t(String key) =>
      _l[locale.languageCode]?[key] ?? _l['ko']![key] ?? key;

  /// 서버 에러 코드를 화면 언어로. **모르는 코드면 null이다** — 그때는 부르는 쪽이
  /// 원문을 남긴다. 여기서 "알 수 없는 오류"로 덮으면, 서버가 새 코드를 내보내기
  /// 시작해도 아무도 눈치채지 못한다.
  ///
  /// `_t`와 달리 키를 그대로 돌려주지 않는 이유도 그것이다 — 화면에
  /// `error_STUDIO_BOARDGAME_NOT_PUBLISHED`가 뜨는 것보다 부르는 쪽의 말이 낫다.
  String? errorMessageOrNull(String code, [Map<String, dynamic> params = const {}]) {
    final key = 'error_$code';
    final template = _l[locale.languageCode]?[key] ?? _l['ko']?[key];
    if (template == null) return null;
    var s = template;
    params.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
    return s;
  }

  /// 자리를 채운 문구. 치환 자리는 `{이름}`이다 — 언어마다 어순이 달라서
  /// 위치가 아니라 이름으로 꽂아야 한다("$count명 · $remaining명"과
  /// "$remaining more · $count ratings"의 순서가 다르다).
  String _f(String key, Map<String, Object?> args) {
    var s = _t(key);
    args.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
    return s;
  }

  // ── 콘텐츠 고지 (§11 — 허구 및 AI 생성 표기) ────────────────────────────
  //
  // 어느 문장을 낼지는 [ContentNotice]가 정한다. 여기는 문구만 갖는다 — 두 언어가
  // 같은 것을 말해야 하므로 나란히 둔다.

  /// AI 근거가 없는 작품 — 허구 고지만.
  String get contentNoticeFiction => _t('contentNoticeFiction');

  /// 이미지가 AI 산출물인 작품.
  String get contentNoticeFictionWithAiImages =>
      _t('contentNoticeFictionWithAiImages');

  /// 목록 한 줄에 얹는 짧은 표시 — 허구는 넣지 않는다.
  String get contentNoticeAiImagesShort => _t('contentNoticeAiImagesShort');

  // 공통
  String get retry => _t('retry');
  String get cancel => _t('cancel');

  // 가입 — frontend와 같은 구성(총괄 확정 2026-08). 필드도 규칙도 저쪽과 같다.
  String get commentSendFailed => _t('commentSendFailed');
  String get rules => _t('rules');
  String get rulesLoadFailed => _t('rulesLoadFailed');
  String get rulesEmpty => _t('rulesEmpty');
  String rulesPlayers(int count) => _f('rulesPlayers', {'count': count});
  String get signupTitle => _t('signupTitle');
  String get signupDescription => _t('signupDescription');
  String get signupNickname => _t('signupNickname');
  String get signupNicknameHint => _t('signupNicknameHint');
  String get signupBirthDate => _t('signupBirthDate');
  String get signupBirthDateHint => _t('signupBirthDateHint');
  String get signupBirthDateRequired => _t('signupBirthDateRequired');
  String get signupUnder14 => _t('signupUnder14');
  String get signupAgreeTerms => _t('signupAgreeTerms');
  String get signupAgreePrivacy => _t('signupAgreePrivacy');
  String get signupAgreeNotification => _t('signupAgreeNotification');
  String get signupTermsRequired => _t('signupTermsRequired');
  String get signupPrivacyRequired => _t('signupPrivacyRequired');
  String get signupSubmit => _t('signupSubmit');
  String get signupView => _t('signupView');
  String get signupFailed => _t('signupFailed');
  String get termsTitle => _t('termsTitle');
  String get privacyTitle => _t('privacyTitle');
  String get termsLoadFailed => _t('termsLoadFailed');
  String get delete => _t('delete');
  String get send => _t('send');
  String get listLoadFailed => _t('listLoadFailed');

  // books (전자책·웹툰)
  String get tabEbooks => _t('tabEbooks');
  String get tabComics => _t('tabComics');
  String get noEbooks => _t('noEbooks');
  String get noComics => _t('noComics');
  String chapterCount(int n) => _f('chapterCount', {'n': n});
  String pageCount(int n) => _f('pageCount', {'n': n});
  String get ebookLoadFailed => _t('ebookLoadFailed');
  String get workLoadFailed => _t('workLoadFailed');
  String get noPages => _t('noPages');

  // reels (쇼츠)
  String get noReels => _t('noReels');
  String approxSeconds(int n) => _f('approxSeconds', {'n': n});
  String get playFailed => _t('playFailed');

  // community (작가·작품)
  String get authorTitle => _t('authorTitle');
  String get authorLoadFailed => _t('authorLoadFailed');
  String get noPublicWorks => _t('noPublicWorks');
  String get noPublicWorksYet => _t('noPublicWorksYet');
  String get workTitle => _t('workTitle');
  String get era => _t('era');
  String get background => _t('background');
  String get derivative => _t('derivative');

  // community — 세계 (society)
  String get worldsTitle => _t('worldsTitle');
  String get noWorlds => _t('noWorlds');
  String get worldPlaces => _t('worldPlaces');
  String get worldLinks => _t('worldLinks');
  String worldNow(Object now) => _f('worldNow', {'now': now});
  /// 모르는 모드는 서버 값 그대로 — 새 모드가 생겨도 키 이름이 화면에 뜨지 않는다.
  String clockMode(String mode) => _l['ko']!.containsKey('clockMode_$mode')
      ? _t('clockMode_$mode')
      : mode;
  String get linkOpen => _t('linkOpen');
  String get linkClosed => _t('linkClosed');
  String get linkAlwaysOpen => _t('linkAlwaysOpen');
  String linkOpensIn(Object time) => _f('linkOpensIn', {'time': time});
  String linkClosesIn(Object time) => _f('linkClosesIn', {'time': time});
  String get linkMovement => _t('linkMovement');
  String get linkMessaging => _t('linkMessaging');
  String get linkHold => _t('linkHold');
  String durDaysHours(int d, int h) => _f('durDaysHours', {'d': d, 'h': h});
  String durHoursMinutes(int h, int m) => _f('durHoursMinutes', {'h': h, 'm': m});
  String durMinutes(int m) => _f('durMinutes', {'m': m});

  // 덧글
  String get comments => _t('comments');
  String get noComments => _t('noComments');
  String get writeComment => _t('writeComment');
  String get sending => _t('sending');
  String get deleteCommentConfirm => _t('deleteCommentConfirm');
  String get commentSettings => _t('commentSettings');
  String get settingsLoadFailed => _t('settingsLoadFailed');
  String get allowAuthorComments => _t('allowAuthorComments');
  String get allowWorkComments => _t('allowWorkComments');
  String get appliesToAllWorks => _t('appliesToAllWorks');
  String get commentSettingsNote => _t('commentSettingsNote');

  // games — 보드게임 · 월드 · VN 세 갈래
  String get tabBoardgames => _t('tabBoardgames');
  String get tabWorld => _t('tabWorld');
  String get tabVn => _t('tabVn');
  String get worldNotBrowsable => _t('worldNotBrowsable');
  String get vnLivesInMainApp => _t('vnLivesInMainApp');
  String get vnOpenMainApp => _t('vnOpenMainApp');
  String get vnOpenFailed => _t('vnOpenFailed');
  String get vnPlay => _t('vnPlay');
  String get noGames => _t('noGames');
  // Unity 임베드가 이 빌드에 없을 때. 예전의 unityLater('임베드 이후에 됩니다')는
  // 더 이상 사실이 아니다 — 임베드는 됐고, 없는 것은 이 빌드의 unityLibrary다.
  String get gameHostMissing => _t('gameHostMissing');
  String get gameOpening => _t('gameOpening');
  String get gameRunning => _t('gameRunning');
  String get gameOpenFailed => _t('gameOpenFailed');
  String get gameSignInToPlay => _t('gameSignInToPlay');
  String get play => _t('play');
  String get rate => _t('rate');
  String ratingNone(Object v) => _f('ratingNone', {'v': v});
  String ratingPending(Object v, Object count, Object remaining) => _f('ratingPending', {'v': v, 'count': count, 'remaining': remaining});
  String ratingSummary(Object v, Object? fun, Object? function, Object? difficulty,
          Object count) => _f('ratingSummary', {'v': v, 'fun': fun, 'function': function, 'difficulty': difficulty, 'count': count});
  String get sessionExpired => _t('sessionExpired');
  String get ratingSendFailed => _t('ratingSendFailed');
  String get axisFun => _t('axisFun');
  String get axisFunction => _t('axisFunction');
  String get axisDifficulty => _t('axisDifficulty');
  String get alreadyRated => _t('alreadyRated');

  // 셸·계정
  String get myPublications => _t('myPublications');
  String get signIn => _t('signIn');
  String get signOut => _t('signOut');
  String get signedInAs => _t('signedInAs');
  String signOutConfirm(Object account) => _f('signOutConfirm', {'account': account});
  String get signedOut => _t('signedOut');
  String get changeFailed => _t('changeFailed');
  String get noStudioBooks => _t('noStudioBooks');
  String get noStudioComics => _t('noStudioComics');
  String get noStudioReels => _t('noStudioReels');
  String get tabReels => _t('tabReels');
  String get shopDescription => _t('shopDescription');

  // 로그인 화면
  String get googleSignInFailed => _t('googleSignInFailed');
  String get appleSignInFailed => _t('appleSignInFailed');
  String get networkFailed => _t('networkFailed');
  String get wrongCredentials => _t('wrongCredentials');
  String get signInFailed => _t('signInFailed');
  String get signInBlurb => _t('signInBlurb');
  String get continueWithGoogle => _t('continueWithGoogle');
  String get continueWithApple => _t('continueWithApple');
  String get signInWithEmail => _t('signInWithEmail');
  String get email => _t('email');
  String get password => _t('password');
}

const Map<String, Map<String, String>> _l = {
  'ko': {
    'contentNoticeFiction': '허구의 창작물입니다.',
    'contentNoticeFictionWithAiImages':
        '허구의 창작물이며, AI로 생성한 이미지가 포함되어 있습니다.',
    'contentNoticeAiImagesShort': 'AI 생성 이미지 포함',

    // 공통
    'retry': '다시 시도',
    'cancel': '취소',
    // 서버 에러 코드 — universe가 부르는 라우트에서 실제로 나오는 것만 둔다.
    // 목록에 없는 코드는 null이 되고, 부르는 쪽 문구가 남는다.
    'error_STUDIO_BOARDGAME_NOT_FOUND': '게임을 찾을 수 없습니다.',
    'error_STUDIO_BOARDGAME_NOT_PUBLISHED': '아직 공개되지 않은 게임입니다.',
    'error_STUDIO_BOARDGAME_CONFLICT': '게임이 그 사이에 바뀌었습니다. 다시 열어 주세요.',
    'error_STUDIO_BOARDGAME_INVALID': '게임 정의가 올바르지 않습니다.',
    'error_CONTENT_NOT_FOUND': '콘텐츠를 찾을 수 없습니다.',
    'error_EBOOK_NOT_FOUND': '전자책을 찾을 수 없습니다.',
    'error_COMIC_NOT_FOUND': '웹툰을 찾을 수 없습니다.',
    'error_REEL_NOT_FOUND': '영상을 찾을 수 없습니다.',
    'error_COMMENT_NOT_FOUND': '이미 사라진 글입니다.',
    'error_COMMENT_TOO_LONG': '덧글이 너무 깁니다.',
    'error_COMMENTS_DISABLED': '이 작품은 댓글을 받지 않습니다.',
    'error_NAME_MODERATION_BLOCKED': '사용할 수 없는 닉네임입니다.',
    'error_ACCOUNT_SUSPENDED': '계정이 영구 정지되었습니다.',
    'error_NETWORK_UNAVAILABLE': '서버와 연결할 수 없습니다.',
    'error_CONNECTION_TIMEOUT': '연결 시간이 초과되었습니다.',
    'commentSendFailed': '덧글을 보내지 못했습니다.',
    'rules': '규칙',
    'rulesLoadFailed': '규칙을 불러오지 못했습니다.',
    'rulesEmpty': '적힌 규칙이 없습니다.',
    'rulesPlayers': '{count}인',
    'signupTitle': '가입 정보',
    'signupDescription': '처음 오셨네요. 아래를 채우면 계정이 만들어집니다.',
    'signupNickname': '닉네임',
    'signupNicknameHint': '12자까지',
    'signupBirthDate': '생년월일',
    'signupBirthDateHint': '생년월일 선택',
    'signupBirthDateRequired': '생년월일을 선택해 주세요.',
    'signupUnder14': '만 14세 이상만 가입할 수 있습니다.',
    'signupAgreeTerms': '이용약관에 동의합니다 (필수)',
    'signupAgreePrivacy': '개인정보 처리방침에 동의합니다 (필수)',
    'signupAgreeNotification': '알림 수신에 동의합니다 (선택)',
    'signupTermsRequired': '이용약관에 동의하셔야 합니다.',
    'signupPrivacyRequired': '개인정보 처리방침에 동의하셔야 합니다.',
    'signupSubmit': '가입',
    'signupView': '보기',
    'signupFailed': '가입하지 못했습니다. 잠시 후 다시 시도해 주세요.',
    'termsTitle': '이용약관',
    'privacyTitle': '개인정보 처리방침',
    'termsLoadFailed': '문서를 지금 불러올 수 없습니다. 네트워크를 확인해 주세요.',
    'delete': '지우기',
    'send': '보내기',
    'listLoadFailed': '목록을 불러오지 못했습니다.',

    // books (전자책·웹툰)
    'tabEbooks': '전자책',
    'tabComics': '웹툰',
    'noEbooks': '아직 공개된 전자책이 없습니다.',
    'noComics': '아직 공개된 웹툰이 없습니다.',
    'chapterCount': '{n}장',
    'pageCount': '{n}장',
    'ebookLoadFailed': '전자책을 불러오지 못했습니다.',
    'workLoadFailed': '작품을 불러오지 못했습니다.',
    'noPages': '페이지가 없습니다.',

    // reels (쇼츠)
    'noReels': '아직 공개된 쇼츠가 없습니다.',
    'approxSeconds': '약 {n}초',
    'playFailed': '영상을 재생하지 못했습니다.',

    // community (작가·작품)
    'authorTitle': '작가',
    'authorLoadFailed': '작가 페이지를 불러오지 못했습니다.',
    'noPublicWorks': '공개된 작품이 없습니다.',
    'noPublicWorksYet': '아직 공개된 작품이 없습니다.',
    'workTitle': '작품',
    'era': '시대',
    'background': '배경',
    'derivative': '2차 창작',

    // community — 세계 (society)
    'worldsTitle': '세계',
    'noWorlds': '아직 세계가 없습니다.',
    'worldPlaces': '장소',
    'worldLinks': '연결',
    'worldNow': '지금 {now}',
    'clockMode_real': '실시간',
    'clockMode_scaled': '배속',
    'clockMode_paused': '멈춤',
    'clockMode_manual': '수동',
    'linkOpen': '열림',
    'linkClosed': '닫힘',
    'linkAlwaysOpen': '늘 열림',
    'linkOpensIn': '{time} 후 열림',
    'linkClosesIn': '{time} 후 닫힘',
    'linkMovement': '이동',
    'linkMessaging': '연락',
    'linkHold': '닫힌 동안 연락 보류',
    'durDaysHours': '{d}일 {h}시간',
    'durHoursMinutes': '{h}시간 {m}분',
    'durMinutes': '{m}분',

    // 덧글
    'comments': '덧글',
    'noComments': '아직 덧글이 없습니다.',
    'writeComment': '덧글 남기기',
    'sending': '보내는 중',
    'deleteCommentConfirm': '이 덧글을 지울까요?',
    'commentSettings': '덧글 설정',
    'settingsLoadFailed': '설정을 불러오지 못했습니다.',
    'allowAuthorComments': '작가 페이지에 덧글 받기',
    'allowWorkComments': '작품 페이지에 덧글 받기',
    'appliesToAllWorks': '내 작품 전체에 적용됩니다.',
    'commentSettingsNote': '끄면 이미 달린 덧글은 보이지 않게 될 뿐 지워지지 않습니다. 다시 켜면 그대로 돌아옵니다.\n덧글은 쓴 사람과 내가 지울 수 있습니다.',

    // games
    'tabBoardgames': '보드게임',
    'tabWorld': '월드',
    'tabVn': '비주얼 노벨',
    'worldNotBrowsable': '월드는 아직 둘러볼 수 없습니다.',
    'vnLivesInMainApp': '비주얼 노벨은 Liv-ay 본 앱에서 읽습니다.',
    'vnOpenMainApp': '본 앱 열기',
    'vnOpenFailed': '링크를 열지 못했습니다.',
    'vnPlay': '플레이',
    'noGames': '아직 공개된 게임이 없습니다.',
    'gameHostMissing': '이 빌드에는 게임 실행 모듈이 없습니다.',
    'gameOpening': '게임을 여는 중입니다…',
    'gameRunning': '게임이 실행 중입니다.',
    'gameOpenFailed': '게임을 열지 못했습니다.',
    'gameSignInToPlay': '게임을 실행하려면 로그인이 필요합니다.',
    'play': '실행',
    'rate': '평가',
    'ratingNone': 'v{v} · 평가 없음',
    'ratingPending': 'v{v} · 평가 {count}명 · {remaining}명 더 모이면 공개',
    'ratingSummary': 'v{v} · 재미 {fun} · 기능 {function} · 난이도 {difficulty} ({count}명)',
    'sessionExpired': '로그인이 만료되었습니다. 다시 로그인해 주세요.',
    'ratingSendFailed': '평가를 보내지 못했습니다.',
    'axisFun': '재미',
    'axisFunction': '기능',
    'axisDifficulty': '난이도',
    'alreadyRated': '이미 매긴 평가입니다 — 다시 보내면 값이 바뀝니다.',

    // 셸·계정
    'myPublications': '내 발행물',
    'tabReels': '쇼츠',
    'noStudioComics': 'Studio에서 보낸 웹툰이 없습니다.',
    'noStudioReels': 'Studio에서 보낸 쇼츠가 없습니다.',
    'signIn': '로그인',
    'signOut': '로그아웃',
    'signedInAs': '로그인한 계정',
    'signOutConfirm': '{account}에서 로그아웃할까요?',
    'signedOut': '로그아웃했습니다.',
    'changeFailed': '바꾸지 못했습니다.',
    'noStudioBooks': 'Studio에서 보낸 전자책이 없습니다.',
    'shopDescription': '굿즈 판매 · 경매',

    // 로그인 화면
    'googleSignInFailed': 'Google 로그인에 실패했습니다.',
    'appleSignInFailed': 'Apple 로그인에 실패했습니다.',
    'networkFailed': '네트워크에 연결하지 못했습니다.',
    'wrongCredentials': '이메일 또는 비밀번호가 맞지 않습니다.',
    'signInFailed': '로그인에 실패했습니다.',
    'signInBlurb': 'Liv-ay 계정으로 로그인하면 게임을 실행하고 평가할 수 있습니다.\n둘러보기와 규칙 읽기는 로그인 없이도 됩니다.',
    'continueWithGoogle': 'Google로 계속',
    'continueWithApple': 'Apple로 계속',
    'signInWithEmail': '이메일로 로그인',
    'email': '이메일',
    'password': '비밀번호',
  },
  'en': {
    'contentNoticeFiction': 'This is a work of fiction.',
    'contentNoticeFictionWithAiImages':
        'This is a work of fiction and includes AI-generated images.',
    'contentNoticeAiImagesShort': 'Includes AI-generated images',

    // 공통
    'retry': 'Retry',
    'cancel': 'Cancel',
    'error_STUDIO_BOARDGAME_NOT_FOUND': 'That game could not be found.',
    'error_STUDIO_BOARDGAME_NOT_PUBLISHED': 'That game is not public yet.',
    'error_STUDIO_BOARDGAME_CONFLICT': 'The game changed in the meantime. Please open it again.',
    'error_STUDIO_BOARDGAME_INVALID': 'That game definition is not valid.',
    'error_CONTENT_NOT_FOUND': 'That content could not be found.',
    'error_EBOOK_NOT_FOUND': 'That ebook could not be found.',
    'error_COMIC_NOT_FOUND': 'That comic could not be found.',
    'error_REEL_NOT_FOUND': 'That video could not be found.',
    'error_COMMENT_NOT_FOUND': 'That comment is already gone.',
    'error_COMMENT_TOO_LONG': 'That comment is too long.',
    'error_COMMENTS_DISABLED': 'This work does not take comments.',
    'error_NAME_MODERATION_BLOCKED': 'That nickname cannot be used.',
    'error_ACCOUNT_SUSPENDED': 'This account has been permanently suspended.',
    'error_NETWORK_UNAVAILABLE': 'Cannot reach the server.',
    'error_CONNECTION_TIMEOUT': 'The connection timed out.',
    'commentSendFailed': 'Could not send your comment.',
    'rules': 'Rules',
    'rulesLoadFailed': 'Could not load the rules.',
    'rulesEmpty': 'No rules were written.',
    'rulesPlayers': '{count} players',
    'signupTitle': 'Create your account',
    'signupDescription': 'First time here. Fill this in and your account is made.',
    'signupNickname': 'Nickname',
    'signupNicknameHint': 'Up to 12 characters',
    'signupBirthDate': 'Date of birth',
    'signupBirthDateHint': 'Pick a date',
    'signupBirthDateRequired': 'Please pick your date of birth.',
    'signupUnder14': 'You must be at least 14 to sign up.',
    'signupAgreeTerms': 'I agree to the Terms of Service (required)',
    'signupAgreePrivacy': 'I agree to the Privacy Policy (required)',
    'signupAgreeNotification': 'I agree to receive notifications (optional)',
    'signupTermsRequired': 'You must agree to the Terms of Service.',
    'signupPrivacyRequired': 'You must agree to the Privacy Policy.',
    'signupSubmit': 'Sign up',
    'signupView': 'View',
    'signupFailed': 'Could not sign you up. Please try again shortly.',
    'termsTitle': 'Terms of Service',
    'privacyTitle': 'Privacy Policy',
    'termsLoadFailed': 'Cannot load the document right now. Check your connection.',
    'delete': 'Delete',
    'send': 'Send',
    'listLoadFailed': 'Couldn\'t load the list.',

    // books (전자책·웹툰)
    'tabEbooks': 'E-books',
    'tabComics': 'Webtoons',
    'noEbooks': 'No e-books have been published yet.',
    'noComics': 'No webtoons have been published yet.',
    'chapterCount': '{n} chapters',
    'pageCount': '{n} pages',
    'ebookLoadFailed': 'Couldn\'t load the e-book.',
    'workLoadFailed': 'Couldn\'t load this work.',
    'noPages': 'There are no pages.',

    // reels (쇼츠)
    'noReels': 'No shorts have been published yet.',
    'approxSeconds': 'about {n}s',
    'playFailed': 'Couldn\'t play the video.',

    // community (작가·작품)
    'authorTitle': 'Author',
    'authorLoadFailed': 'Couldn\'t load the author page.',
    'noPublicWorks': 'No public works.',
    'noPublicWorksYet': 'No works have been published yet.',
    'workTitle': 'Work',
    'era': 'Era',
    'background': 'Setting',
    'derivative': 'Fan work',

    // community — 세계 (society)
    'worldsTitle': 'Worlds',
    'noWorlds': 'No worlds yet.',
    'worldPlaces': 'Places',
    'worldLinks': 'Links',
    'worldNow': 'now {now}',
    'clockMode_real': 'Real time',
    'clockMode_scaled': 'Scaled',
    'clockMode_paused': 'Paused',
    'clockMode_manual': 'Manual',
    'linkOpen': 'Open',
    'linkClosed': 'Closed',
    'linkAlwaysOpen': 'Always open',
    'linkOpensIn': 'opens in {time}',
    'linkClosesIn': 'closes in {time}',
    'linkMovement': 'Travel',
    'linkMessaging': 'Messaging',
    'linkHold': 'Holds messages while closed',
    'durDaysHours': '{d}d {h}h',
    'durHoursMinutes': '{h}h {m}m',
    'durMinutes': '{m}m',

    // 덧글
    'comments': 'Comments',
    'noComments': 'No comments yet.',
    'writeComment': 'Leave a comment',
    'sending': 'Sending',
    'deleteCommentConfirm': 'Delete this comment?',
    'commentSettings': 'Comment settings',
    'settingsLoadFailed': 'Couldn\'t load your settings.',
    'allowAuthorComments': 'Allow comments on my author page',
    'allowWorkComments': 'Allow comments on my works',
    'appliesToAllWorks': 'Applies to all of your works.',
    'commentSettingsNote': 'Turning this off hides existing comments rather than deleting them; turning it back on restores them.\nComments can be deleted by their author or by you.',

    // games
    'tabBoardgames': 'Board games',
    'tabWorld': 'Worlds',
    'tabVn': 'Visual novels',
    'worldNotBrowsable': "Worlds aren't browsable yet.",
    'vnLivesInMainApp': 'Visual novels are read in the main Liv-ay app.',
    'vnOpenMainApp': 'Open the app',
    'vnOpenFailed': "Couldn't open the link.",
    'vnPlay': 'Play',
    'noGames': 'No games have been published yet.',
    'gameHostMissing': 'This build has no game runtime.',
    'gameOpening': 'Opening the game…',
    'gameRunning': 'The game is running.',
    'gameOpenFailed': "Couldn't open the game.",
    'gameSignInToPlay': 'Sign in to play this game.',
    'play': 'Play',
    'rate': 'Rate',
    'ratingNone': 'v{v} · no ratings',
    'ratingPending': 'v{v} · {count} ratings · {remaining} more to reveal',
    'ratingSummary': 'v{v} · fun {fun} · function {function} · difficulty {difficulty} ({count})',
    'sessionExpired': 'Your session expired. Please sign in again.',
    'ratingSendFailed': 'Couldn\'t send your rating.',
    'axisFun': 'Fun',
    'axisFunction': 'Function',
    'axisDifficulty': 'Difficulty',
    'alreadyRated': 'You\'ve rated this before — sending again replaces it.',

    // 셸·계정
    'myPublications': 'My publications',
    'tabReels': 'Shorts',
    'noStudioComics': 'Nothing published from Studio yet.',
    'noStudioReels': 'Nothing published from Studio yet.',
    'signIn': 'Sign in',
    'signOut': 'Sign out',
    'signedInAs': 'Signed in as',
    'signOutConfirm': 'Sign out of {account}?',
    'signedOut': 'Signed out.',
    'changeFailed': 'Couldn\'t change it.',
    'noStudioBooks': 'Nothing published from Studio yet.',
    'shopDescription': 'Goods · auctions',

    // 로그인 화면
    'googleSignInFailed': 'Google sign-in failed.',
    'appleSignInFailed': 'Apple sign-in failed.',
    'networkFailed': 'Couldn\'t reach the network.',
    'wrongCredentials': 'That email or password is incorrect.',
    'signInFailed': 'Sign-in failed.',
    'signInBlurb': 'Sign in with a Liv-ay account to play and rate games.\nBrowsing and reading the rules work without signing in.',
    'continueWithGoogle': 'Continue with Google',
    'continueWithApple': 'Continue with Apple',
    'signInWithEmail': 'Sign in with email',
    'email': 'Email',
    'password': 'Password',
  },
  'ja': {
    'contentNoticeFiction': 'これはフィクションです。',
    'contentNoticeFictionWithAiImages':
        'これはフィクションであり、AIで生成した画像を含みます。',
    'contentNoticeAiImagesShort': 'AI生成画像を含む',

    // 공통
    'retry': '再試行',
    'cancel': 'キャンセル',
    'error_STUDIO_BOARDGAME_NOT_FOUND': 'ゲームが見つかりません。',
    'error_STUDIO_BOARDGAME_NOT_PUBLISHED': 'まだ公開されていないゲームです。',
    'error_STUDIO_BOARDGAME_CONFLICT': 'ゲームがその間に変わりました。もう一度開いてください。',
    'error_STUDIO_BOARDGAME_INVALID': 'ゲーム定義が正しくありません。',
    'error_CONTENT_NOT_FOUND': 'コンテンツが見つかりません。',
    'error_EBOOK_NOT_FOUND': '電子書籍が見つかりません。',
    'error_COMIC_NOT_FOUND': 'ウェブトゥーンが見つかりません。',
    'error_REEL_NOT_FOUND': '動画が見つかりません。',
    'error_COMMENT_NOT_FOUND': 'その投稿はすでにありません。',
    'error_COMMENT_TOO_LONG': 'コメントが長すぎます。',
    'error_COMMENTS_DISABLED': 'この作品はコメントを受け付けていません。',
    'error_NAME_MODERATION_BLOCKED': '使用できないニックネームです。',
    'error_ACCOUNT_SUSPENDED': 'アカウントが永久停止されました。',
    'error_NETWORK_UNAVAILABLE': 'サーバーに接続できません。',
    'error_CONNECTION_TIMEOUT': '接続がタイムアウトしました。',
    'commentSendFailed': 'コメントを送信できませんでした。',
    'rules': 'ルール',
    'rulesLoadFailed': 'ルールを読み込めませんでした。',
    'rulesEmpty': '記載されたルールがありません。',
    'rulesPlayers': '{count}人',
    'signupTitle': '登録情報',
    'signupDescription': 'はじめまして。以下を入力するとアカウントが作成されます。',
    'signupNickname': 'ニックネーム',
    'signupNicknameHint': '12文字まで',
    'signupBirthDate': '生年月日',
    'signupBirthDateHint': '生年月日を選択',
    'signupBirthDateRequired': '生年月日を選択してください。',
    'signupUnder14': '満14歳以上のみ登録できます。',
    'signupAgreeTerms': '利用規約に同意します（必須）',
    'signupAgreePrivacy': 'プライバシーポリシーに同意します（必須）',
    'signupAgreeNotification': '通知の受信に同意します（任意）',
    'signupTermsRequired': '利用規約への同意が必要です。',
    'signupPrivacyRequired': 'プライバシーポリシーへの同意が必要です。',
    'signupSubmit': '登録',
    'signupView': '見る',
    'signupFailed': '登録できませんでした。しばらくしてからもう一度お試しください。',
    'termsTitle': '利用規約',
    'privacyTitle': 'プライバシーポリシー',
    'termsLoadFailed': '今は文書を読み込めません。通信環境をご確認ください。',
    'delete': '削除',
    'send': '送信',
    'listLoadFailed': '一覧を読み込めませんでした。',

    // books (전자책·웹툰)
    'tabEbooks': '電子書籍',
    'tabComics': 'ウェブトゥーン',
    'noEbooks': '公開された電子書籍はまだありません。',
    'noComics': '公開されたウェブトゥーンはまだありません。',
    'chapterCount': '{n}章',
    'pageCount': '{n}ページ',
    'ebookLoadFailed': '電子書籍を読み込めませんでした。',
    'workLoadFailed': '作品を読み込めませんでした。',
    'noPages': 'ページがありません。',

    // reels (쇼츠)
    'noReels': '公開されたショートはまだありません。',
    'approxSeconds': '約{n}秒',
    'playFailed': '動画を再生できませんでした。',

    // community (작가·작품)
    'authorTitle': '作者',
    'authorLoadFailed': '作者ページを読み込めませんでした。',
    'noPublicWorks': '公開された作品はありません。',
    'noPublicWorksYet': '公開された作品はまだありません。',
    'workTitle': '作品',
    'era': '時代',
    'background': '背景',
    'derivative': '二次創作',

    // community — 세계 (society)
    'worldsTitle': '世界',
    'noWorlds': '世界はまだありません。',
    'worldPlaces': '場所',
    'worldLinks': 'つながり',
    'worldNow': '現在 {now}',
    'clockMode_real': 'リアルタイム',
    'clockMode_scaled': '倍速',
    'clockMode_paused': '停止中',
    'clockMode_manual': '手動',
    'linkOpen': '開通中',
    'linkClosed': '閉鎖中',
    'linkAlwaysOpen': '常時開通',
    'linkOpensIn': '{time}後に開く',
    'linkClosesIn': '{time}後に閉じる',
    'linkMovement': '移動',
    'linkMessaging': '連絡',
    'linkHold': '閉鎖中の連絡は保留',
    'durDaysHours': '{d}日{h}時間',
    'durHoursMinutes': '{h}時間{m}分',
    'durMinutes': '{m}分',

    // 덧글
    'comments': 'コメント',
    'noComments': 'まだコメントはありません。',
    'writeComment': 'コメントを書く',
    'sending': '送信中',
    'deleteCommentConfirm': 'このコメントを削除しますか？',
    'commentSettings': 'コメント設定',
    'settingsLoadFailed': '設定を読み込めませんでした。',
    'allowAuthorComments': '作者ページでコメントを受け付ける',
    'allowWorkComments': '作品ページでコメントを受け付ける',
    'appliesToAllWorks': 'あなたの全作品に適用されます。',
    'commentSettingsNote': 'オフにしても既存のコメントは削除されず、見えなくなるだけです。再びオンにすれば元に戻ります。\nコメントは書いた人とあなたが削除できます。',

    // games
    'tabBoardgames': 'ボードゲーム',
    'tabWorld': 'ワールド',
    'tabVn': 'ビジュアルノベル',
    'worldNotBrowsable': 'ワールドはまだ閲覧できません。',
    'vnLivesInMainApp': 'ビジュアルノベルは Liv-ay 本体アプリで読みます。',
    'vnOpenMainApp': '本体アプリを開く',
    'vnOpenFailed': 'リンクを開けませんでした。',
    'vnPlay': 'プレイ',
    'noGames': '公開されたゲームはまだありません。',
    'gameHostMissing': 'このビルドにはゲーム実行モジュールがありません。',
    'gameOpening': 'ゲームを開いています…',
    'gameRunning': 'ゲームが実行中です。',
    'gameOpenFailed': 'ゲームを開けませんでした。',
    'gameSignInToPlay': 'ゲームをプレイするにはログインが必要です。',
    'play': 'プレイ',
    'rate': '評価',
    'ratingNone': 'v{v}・評価なし',
    'ratingPending': 'v{v}・評価{count}件・あと{remaining}件で公開',
    'ratingSummary': 'v{v}・面白さ{fun}・機能{function}・難易度{difficulty}（{count}件）',
    'sessionExpired': 'ログインの有効期限が切れました。もう一度ログインしてください。',
    'ratingSendFailed': '評価を送信できませんでした。',
    'axisFun': '面白さ',
    'axisFunction': '機能',
    'axisDifficulty': '難易度',
    'alreadyRated': 'すでに評価済みです — もう一度送ると値が変わります。',

    // 셸·계정
    'myPublications': '発行した作品',
    'tabReels': 'ショート',
    'noStudioComics': 'Studioから届いたウェブトゥーンはありません。',
    'noStudioReels': 'Studioから届いたショートはありません。',
    'signIn': 'ログイン',
    'signOut': 'ログアウト',
    'signedInAs': 'ログイン中のアカウント',
    'signOutConfirm': '{account}からログアウトしますか？',
    'signedOut': 'ログアウトしました。',
    'changeFailed': '変更できませんでした。',
    'noStudioBooks': 'Studioから届いた電子書籍はありません。',
    'shopDescription': 'グッズ販売・オークション',

    // 로그인 화면
    'googleSignInFailed': 'Googleログインに失敗しました。',
    'appleSignInFailed': 'Appleログインに失敗しました。',
    'networkFailed': 'ネットワークに接続できませんでした。',
    'wrongCredentials': 'メールアドレスまたはパスワードが違います。',
    'signInFailed': 'ログインに失敗しました。',
    'signInBlurb': 'Liv-ayアカウントでログインするとゲームをプレイし、評価できます。\n閲覧とルールの確認はログインなしでもできます。',
    'continueWithGoogle': 'Googleで続ける',
    'continueWithApple': 'Appleで続ける',
    'signInWithEmail': 'メールでログイン',
    'email': 'メールアドレス',
    'password': 'パスワード',
  },
  'zh': {
    'contentNoticeFiction': '本作品为虚构创作。',
    'contentNoticeFictionWithAiImages':
        '本作品为虚构创作，并包含 AI 生成的图像。',
    'contentNoticeAiImagesShort': '包含 AI 生成图像',

    // 공통
    'retry': '重试',
    'cancel': '取消',
    'error_STUDIO_BOARDGAME_NOT_FOUND': '找不到该游戏。',
    'error_STUDIO_BOARDGAME_NOT_PUBLISHED': '该游戏尚未公开。',
    'error_STUDIO_BOARDGAME_CONFLICT': '游戏在此期间已更改，请重新打开。',
    'error_STUDIO_BOARDGAME_INVALID': '游戏定义无效。',
    'error_CONTENT_NOT_FOUND': '找不到该内容。',
    'error_EBOOK_NOT_FOUND': '找不到该电子书。',
    'error_COMIC_NOT_FOUND': '找不到该漫画。',
    'error_REEL_NOT_FOUND': '找不到该视频。',
    'error_COMMENT_NOT_FOUND': '该内容已不存在。',
    'error_COMMENT_TOO_LONG': '评论过长。',
    'error_COMMENTS_DISABLED': '该作品不接受评论。',
    'error_NAME_MODERATION_BLOCKED': '该昵称无法使用。',
    'error_ACCOUNT_SUSPENDED': '账号已被永久停用。',
    'error_NETWORK_UNAVAILABLE': '无法连接服务器。',
    'error_CONNECTION_TIMEOUT': '连接超时。',
    'commentSendFailed': '评论发送失败。',
    'rules': '规则',
    'rulesLoadFailed': '无法加载规则。',
    'rulesEmpty': '没有已记录的规则。',
    'rulesPlayers': '{count} 人',
    'signupTitle': '注册信息',
    'signupDescription': '初次见面。填写以下内容即可创建账号。',
    'signupNickname': '昵称',
    'signupNicknameHint': '最多 12 个字',
    'signupBirthDate': '出生日期',
    'signupBirthDateHint': '选择出生日期',
    'signupBirthDateRequired': '请选择出生日期。',
    'signupUnder14': '需年满 14 周岁才能注册。',
    'signupAgreeTerms': '我同意服务条款（必填）',
    'signupAgreePrivacy': '我同意隐私政策（必填）',
    'signupAgreeNotification': '我同意接收通知（选填）',
    'signupTermsRequired': '需要同意服务条款。',
    'signupPrivacyRequired': '需要同意隐私政策。',
    'signupSubmit': '注册',
    'signupView': '查看',
    'signupFailed': '注册失败，请稍后再试。',
    'termsTitle': '服务条款',
    'privacyTitle': '隐私政策',
    'termsLoadFailed': '目前无法加载文档，请检查网络。',
    'delete': '删除',
    'send': '发送',
    'listLoadFailed': '无法加载列表。',

    // books (전자책·웹툰)
    'tabEbooks': '电子书',
    'tabComics': '网络漫画',
    'noEbooks': '还没有公开的电子书。',
    'noComics': '还没有公开的网络漫画。',
    'chapterCount': '{n}章',
    'pageCount': '{n}页',
    'ebookLoadFailed': '无法加载电子书。',
    'workLoadFailed': '无法加载作品。',
    'noPages': '没有页面。',

    // reels (쇼츠)
    'noReels': '还没有公开的短片。',
    'approxSeconds': '约{n}秒',
    'playFailed': '无法播放视频。',

    // community (작가·작품)
    'authorTitle': '作者',
    'authorLoadFailed': '无法加载作者页面。',
    'noPublicWorks': '没有公开的作品。',
    'noPublicWorksYet': '还没有公开的作品。',
    'workTitle': '作品',
    'era': '时代',
    'background': '背景',
    'derivative': '二次创作',

    // community — 세계 (society)
    'worldsTitle': '世界',
    'noWorlds': '还没有世界。',
    'worldPlaces': '地点',
    'worldLinks': '连接',
    'worldNow': '当前 {now}',
    'clockMode_real': '实时',
    'clockMode_scaled': '倍速',
    'clockMode_paused': '暂停',
    'clockMode_manual': '手动',
    'linkOpen': '开启',
    'linkClosed': '关闭',
    'linkAlwaysOpen': '常开',
    'linkOpensIn': '{time}后开启',
    'linkClosesIn': '{time}后关闭',
    'linkMovement': '移动',
    'linkMessaging': '联络',
    'linkHold': '关闭期间联络暂存',
    'durDaysHours': '{d}天{h}小时',
    'durHoursMinutes': '{h}小时{m}分钟',
    'durMinutes': '{m}分钟',

    // 덧글
    'comments': '评论',
    'noComments': '还没有评论。',
    'writeComment': '写评论',
    'sending': '发送中',
    'deleteCommentConfirm': '要删除这条评论吗？',
    'commentSettings': '评论设置',
    'settingsLoadFailed': '无法加载设置。',
    'allowAuthorComments': '在作者页面接收评论',
    'allowWorkComments': '在作品页面接收评论',
    'appliesToAllWorks': '适用于你的所有作品。',
    'commentSettingsNote': '关闭后已有评论只是隐藏，不会被删除；再次开启即可恢复。\n评论可由撰写者或你删除。',

    // games
    'tabBoardgames': '桌游',
    'tabWorld': '世界',
    'tabVn': '视觉小说',
    'worldNotBrowsable': '世界暂时还无法浏览。',
    'vnLivesInMainApp': '视觉小说在 Liv-ay 主应用中阅读。',
    'vnOpenMainApp': '打开主应用',
    'vnOpenFailed': '无法打开链接。',
    'vnPlay': '开始',
    'noGames': '还没有公开的游戏。',
    'gameHostMissing': '此版本不包含游戏运行模块。',
    'gameOpening': '正在打开游戏…',
    'gameRunning': '游戏正在运行。',
    'gameOpenFailed': '无法打开游戏。',
    'gameSignInToPlay': '运行游戏需要登录。',
    'play': '运行',
    'rate': '评价',
    'ratingNone': 'v{v} · 暂无评价',
    'ratingPending': 'v{v} · {count} 人评价 · 再有 {remaining} 人即公开',
    'ratingSummary': 'v{v} · 趣味 {fun} · 功能 {function} · 难度 {difficulty}（{count} 人）',
    'sessionExpired': '登录已过期，请重新登录。',
    'ratingSendFailed': '无法提交评价。',
    'axisFun': '趣味',
    'axisFunction': '功能',
    'axisDifficulty': '难度',
    'alreadyRated': '你已评价过 — 再次提交会覆盖原值。',

    // 셸·계정
    'myPublications': '我的发布',
    'tabReels': '短片',
    'noStudioComics': '没有从 Studio 发布的网络漫画。',
    'noStudioReels': '没有从 Studio 发布的短片。',
    'signIn': '登录',
    'signOut': '退出登录',
    'signedInAs': '已登录账号',
    'signOutConfirm': '要退出 {account} 吗？',
    'signedOut': '已退出登录。',
    'changeFailed': '无法更改。',
    'noStudioBooks': '没有从 Studio 发布的电子书。',
    'shopDescription': '周边销售 · 拍卖',

    // 로그인 화면
    'googleSignInFailed': 'Google 登录失败。',
    'appleSignInFailed': 'Apple 登录失败。',
    'networkFailed': '无法连接网络。',
    'wrongCredentials': '邮箱或密码不正确。',
    'signInFailed': '登录失败。',
    'signInBlurb': '使用 Liv-ay 账号登录即可运行和评价游戏。\n浏览和查看规则无需登录。',
    'continueWithGoogle': '使用 Google 继续',
    'continueWithApple': '使用 Apple 继续',
    'signInWithEmail': '使用邮箱登录',
    'email': '邮箱',
    'password': '密码',
  },
};

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => _l.containsKey(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(AppLocalizations(locale));

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
