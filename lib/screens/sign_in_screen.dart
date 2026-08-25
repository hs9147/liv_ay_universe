import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart'
    show GoogleSignIn, GoogleSignInException, GoogleSignInExceptionCode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../l10n/app_localizations.dart';
import '../services/app_api.dart';
import 'signup_dialog.dart';

/// universe 로그인 — **기존 Liv-ay 계정으로 들어오는 자리**다 (결정 33).
///
/// frontend `auth_screen.dart`의 제공자를 그대로 따른다(같은 Firebase 프로젝트·같은
/// 웹 클라이언트 ID·같은 패키지 버전). **가입 흐름도 같은 구성이다** — 총괄 확정
/// 2026-08. 신규 사용자에게 닉네임·생년월일·약관 동의를 받고 app-api
/// `/auth/register`로 프로필을 만든다.
///
/// universe 자체는 그 프로필을 쓰지 않는다(평가는 uid만 쓴다). 그래도 같은 것을 받는
/// 이유는 **약관 동의의 기준이 앱마다 달라지면 안 되기 때문이다.** 한 계정이 두 앱에
/// 걸쳐 있는데 동의한 문서가 다르면, 무엇에 동의했는지 아무도 말할 수 없다.
///
/// 익명 로그인은 넣지 않았다. frontend에는 있지만, universe에서 계정이 필요한 이유가
/// 평가 하나뿐이고 평가는 **한 사람당 한 번**(결정 29)에 최소 인원 기준(결정 30)이
/// 걸린다 — 재설치로 새로 만들 수 있는 신원은 그 두 규칙을 무의미하게 만든다.
///
/// 성공하면 `true`를 들고 pop한다. 부른 쪽이 하던 일을 이어서 하면 된다.
///
/// **가입은 app-api를 부른다** — universe-api가 아니다(결정 31). `/auth/register`는
/// `app_api.py`에만 마운트돼 있으므로 `LIVAY_APP_API_URL`이 주입돼 있어야 한다.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  String? _busy;

  @override
  void initState() {
    super.initState();
    // frontend와 같은 Firebase/GCP 웹 클라이언트 ID — 같은 프로젝트다.
    GoogleSignIn.instance.initialize(
      serverClientId:
          '131608923919-nfdlbepodrudilem48ohtkmk8psiumrf.apps.googleusercontent.com',
    );
  }

  void _done() => Navigator.of(context).pop(true);

  void _failed(String message) {
    if (!mounted) return;
    setState(() => _busy = null);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Firebase 로그인 뒤 **서버 계정까지** 맞춘다. frontend와 같은 순서다.
  ///
  /// 신규면 가입 입력을 받아 `/auth/register`로 보낸다. 취소하면 Firebase 쪽만 로그인된
  /// 반쪽 상태가 남으므로 **로그아웃까지 되돌린다** — 그 상태로 두면 다음에 들어올 때
  /// 신규가 아니어서 가입 입력을 다시 못 받고, 계정 없는 uid로 평가가 401을 맞는다.
  ///
  /// 재로그인에도 부른다. `/auth/register`는 멱등이고, 그 김에 device_id·device_locale이
  /// 최신으로 갱신된다. 이때는 실패해도 로그인을 되돌리지 않는다 — 이미 있는 계정이라
  /// 갱신이 안 된 것뿐이고, 로그인을 막을 이유가 아니다.
  Future<void> _afterSignIn(UserCredential uc, {String? suggestedName}) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final client = ref.read(appApiProvider);
    final locale = Localizations.localeOf(context).languageCode;
    final isNew = uc.additionalUserInfo?.isNewUser ?? false;

    if (!isNew) {
      try {
        await registerUser(client, uc.user?.displayName ?? '',
            deviceLocale: locale);
      } catch (_) {}
      if (mounted) _done();
      return;
    }

    final signup = await showSignupDialog(context, suggested: suggestedName);
    if (!mounted) return;
    if (signup == null) {
      await FirebaseAuth.instance.signOut();
      if (mounted) setState(() => _busy = null);
      return;
    }

    try {
      await registerUser(
        client,
        signup.nickname.isEmpty ? (suggestedName ?? '') : signup.nickname,
        deviceLocale: locale,
        birthDate: formatDate(signup.birthDate),
      );
      if (signup.notificationAgreed) {
        // 선택 항목이라 실패해도 가입을 되돌리지 않는다.
        try {
          await patchNotifications(client, true);
        } catch (_) {}
      }
    } catch (_) {
      await FirebaseAuth.instance.signOut();
      _failed(l10n.signupFailed);
      return;
    }
    if (mounted) _done();
  }

  Future<void> _google() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = 'google');
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final uc = await FirebaseAuth.instance.signInWithCredential(
        GoogleAuthProvider.credential(idToken: account.authentication.idToken),
      );
      await _afterSignIn(uc, suggestedName: account.displayName?.split(' ').first);
    } on GoogleSignInException catch (e) {
      // 사용자가 취소한 것은 실패가 아니다 — 아무 말도 하지 않는다.
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        if (mounted) setState(() => _busy = null);
        return;
      }
      _failed(l10n.googleSignInFailed);
    } catch (_) {
      _failed(l10n.googleSignInFailed);
    }
  }

  /// Apple은 nonce를 요구한다: 원본은 Firebase에 주고, 해시를 Apple에 준다.
  Future<void> _apple() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = 'apple');
    try {
      const chars =
          '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
      final rng = Random.secure();
      final rawNonce =
          List.generate(32, (_) => chars[rng.nextInt(chars.length)]).join();
      final apple = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: sha256.convert(utf8.encode(rawNonce)).toString(),
      );
      final uc = await FirebaseAuth.instance.signInWithCredential(
        OAuthProvider('apple.com')
            .credential(idToken: apple.identityToken, rawNonce: rawNonce),
      );
      // Apple은 첫 로그인에만 이름을 준다. 그 뒤로는 null이라 신규일 때만 쓸모가 있다.
      await _afterSignIn(uc, suggestedName: apple.givenName);
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) {
        if (mounted) setState(() => _busy = null);
        return;
      }
      _failed(l10n.appleSignInFailed);
    } catch (_) {
      _failed(l10n.appleSignInFailed);
    }
  }

  Future<void> _email() async {
    final l10n = AppLocalizations.of(context);
    final input = await showModalBottomSheet<({String email, String password})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _EmailSheet(),
    );
    if (input == null) return;

    setState(() => _busy = 'email');
    try {
      // 이메일은 **기존 계정으로 들어오는 길**이다(여기서 새 계정을 만들지 않는다).
      // 그래도 _afterSignIn을 거치는 이유는 device_id·device_locale 갱신 때문이고,
      // 혹시 isNewUser로 오면 가입 입력을 받아야 하기 때문이다.
      final uc = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: input.email, password: input.password);
      await _afterSignIn(uc);
    } on FirebaseAuthException catch (e) {
      // 어느 쪽이 틀렸는지 말하지 않는다 — 가입 여부를 확인시켜 주는 응답이 된다.
      _failed(e.code == 'network-request-failed'
          ? l10n.networkFailed
          : l10n.wrongCredentials);
    } catch (_) {
      _failed(l10n.signInFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final showApple = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.signIn)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              l10n.signInBlurb,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            _Button(
              label: l10n.continueWithGoogle,
              busy: _busy == 'google',
              disabled: _busy != null,
              onPressed: _google,
            ),
            if (showApple)
              _Button(
                label: l10n.continueWithApple,
                busy: _busy == 'apple',
                disabled: _busy != null,
                onPressed: _apple,
              ),
            _Button(
              label: l10n.signInWithEmail,
              busy: _busy == 'email',
              disabled: _busy != null,
              onPressed: _email,
            ),
          ],
        ),
      ),
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({
    required this.label,
    required this.busy,
    required this.disabled,
    required this.onPressed,
  });

  final String label;
  final bool busy;
  final bool disabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FilledButton(
        onPressed: disabled ? null : onPressed,
        child: busy
            ? const SizedBox(
                width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(label),
      ),
    );
  }
}

class _EmailSheet extends StatefulWidget {
  const _EmailSheet();

  @override
  State<_EmailSheet> createState() => _EmailSheetState();
}

class _EmailSheetState extends State<_EmailSheet> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(labelText: l10n.email),
          ),
          TextField(
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(labelText: l10n.password),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop((
                email: _email.text.trim(),
                password: _password.text,
              )),
              child: Text(l10n.signIn),
            ),
          ),
        ],
      ),
    );
  }
}
