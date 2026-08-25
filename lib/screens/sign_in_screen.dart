import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart'
    show GoogleSignIn, GoogleSignInException, GoogleSignInExceptionCode;
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import '../l10n/app_localizations.dart';

/// universe 로그인 — **기존 Liv-ay 계정으로 들어오는 자리**다 (결정 33).
///
/// frontend `auth_screen.dart`의 제공자를 그대로 따른다(같은 Firebase 프로젝트·같은
/// 웹 클라이언트 ID·같은 패키지 버전). 다만 **가입 흐름은 옮기지 않았다.** frontend는
/// 신규 사용자에게 닉네임·생년월일·약관 동의를 받고 app-api `/auth/register`로 프로필을
/// 만드는데, universe는 그 프로필을 쓰지 않는다 — 여기서 계정이 필요한 유일한 동작인
/// 평가는 uid만 쓴다. 그 흐름을 반쪽만 옮기면 약관 동의의 기준이 앱마다 달라지므로,
/// 옮기려면 app-api 클라이언트와 약관 화면을 함께 가져와야 한다(총괄 확인 사항).
///
/// 익명 로그인은 넣지 않았다. frontend에는 있지만, universe에서 계정이 필요한 이유가
/// 평가 하나뿐이고 평가는 **한 사람당 한 번**(결정 29)에 최소 인원 기준(결정 30)이
/// 걸린다 — 재설치로 새로 만들 수 있는 신원은 그 두 규칙을 무의미하게 만든다.
///
/// 성공하면 `true`를 들고 pop한다. 부른 쪽이 하던 일을 이어서 하면 된다.
///
/// **빌드 준비물** — 이 저장소에는 아직 `android/`·`ios/`가 없다(Dart 스캐폴드).
/// `flutter create`로 플랫폼 프로젝트를 만든 뒤 Firebase 콘솔·플랫폼 설정이 있어야
/// 실제로 로그인된다: `flutterfire configure`(firebase_options.dart), Android SHA-1
/// 등록, iOS `CFBundleURLSchemes`(REVERSED_CLIENT_ID), Apple은 Sign in with Apple
/// entitlement + Firebase 콘솔에서 제공자 활성화. frontend가 이미 거친 절차다.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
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

  Future<void> _google() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = 'google');
    try {
      final account = await GoogleSignIn.instance.authenticate();
      await FirebaseAuth.instance.signInWithCredential(
        GoogleAuthProvider.credential(idToken: account.authentication.idToken),
      );
      if (mounted) _done();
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
      await FirebaseAuth.instance.signInWithCredential(
        OAuthProvider('apple.com')
            .credential(idToken: apple.identityToken, rawNonce: rawNonce),
      );
      if (mounted) _done();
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
      await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: input.email, password: input.password);
      if (mounted) _done();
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
