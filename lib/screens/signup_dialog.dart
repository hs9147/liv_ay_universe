import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'terms_screen.dart';

/// 가입 입력 — **frontend와 같은 구성**이다 (총괄 확정 2026-08).
///
/// 닉네임·생년월일·약관 동의·개인정보 동의를 받고, 알림 동의는 선택이다. 반쪽만
/// 옮기면 약관 동의 기준이 앱마다 달라지므로 필드도 규칙도 저쪽과 같이 둔다.
///
/// **판정은 여기서 끝나지 않는다.** 만 14세는 화면이 먼저 거르는 것이고, 닉네임
/// 중복·차단 계정 같은 것은 서버가 정한다 — 여기서 막는 것은 서버까지 갈 필요도
/// 없는 입력뿐이다.
class SignupInfo {
  const SignupInfo({
    required this.nickname,
    required this.birthDate,
    this.notificationAgreed = false,
  });

  final String nickname;
  final DateTime birthDate;
  final bool notificationAgreed;
}

Future<SignupInfo?> showSignupDialog(BuildContext context, {String? suggested}) {
  return showDialog<SignupInfo>(
    context: context,
    // 닫으면 로그인만 된 채 계정이 없는 상태로 남는다. 부르는 쪽이 그때
    // signOut까지 하도록, 닫는 길은 취소 버튼 하나로 둔다.
    barrierDismissible: false,
    builder: (_) => _SignupDialog(suggested: suggested),
  );
}

class _SignupDialog extends StatefulWidget {
  const _SignupDialog({this.suggested});

  final String? suggested;

  @override
  State<_SignupDialog> createState() => _SignupDialogState();
}

class _SignupDialogState extends State<_SignupDialog> {
  late final TextEditingController _nickname =
      TextEditingController(text: widget.suggested ?? '');

  DateTime? _birthDate;
  bool _terms = false;
  bool _privacy = false;
  bool _notification = false;
  String? _error;

  @override
  void dispose() {
    _nickname.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      // 만 14세가 기준선이므로 거기서 연다 — 오늘 날짜에서 열면 대부분 사용자가
      // 14년을 거슬러 올라가야 한다.
      initialDate: DateTime(now.year - 14, now.month, now.day),
      firstDate: DateTime(now.year - 100, now.month, now.day),
      lastDate: now,
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    if (_birthDate == null) {
      setState(() => _error = l10n.signupBirthDateRequired);
      return;
    }
    if (!isAtLeast14(_birthDate!)) {
      setState(() => _error = l10n.signupUnder14);
      return;
    }
    if (!_terms) {
      setState(() => _error = l10n.signupTermsRequired);
      return;
    }
    if (!_privacy) {
      setState(() => _error = l10n.signupPrivacyRequired);
      return;
    }
    Navigator.of(context).pop(SignupInfo(
      nickname: _nickname.text.trim(),
      birthDate: _birthDate!,
      notificationAgreed: _notification,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return AlertDialog(
      title: Text(l10n.signupTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.signupDescription, style: theme.textTheme.bodySmall),
            const SizedBox(height: 16),
            TextField(
              controller: _nickname,
              autofocus: true,
              maxLength: 12,
              decoration: InputDecoration(
                labelText: l10n.signupNickname,
                hintText: l10n.signupNicknameHint,
              ),
            ),
            const SizedBox(height: 8),
            Text(l10n.signupBirthDate, style: theme.textTheme.bodySmall),
            const SizedBox(height: 4),
            OutlinedButton.icon(
              onPressed: _pickBirthDate,
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(_birthDate == null
                  ? l10n.signupBirthDateHint
                  : formatDate(_birthDate!)),
            ),
            const SizedBox(height: 8),
            _Agreement(
              value: _terms,
              onChanged: (v) => setState(() => _terms = v ?? false),
              label: l10n.signupAgreeTerms,
              onOpen: () => _openDocument('terms'),
            ),
            _Agreement(
              value: _privacy,
              onChanged: (v) => setState(() => _privacy = v ?? false),
              label: l10n.signupAgreePrivacy,
              onOpen: () => _openDocument('privacy'),
            ),
            _Agreement(
              value: _notification,
              onChanged: (v) => setState(() => _notification = v ?? false),
              label: l10n.signupAgreeNotification,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.signupSubmit)),
      ],
    );
  }

  void _openDocument(String type) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => TermsScreen(type: type)),
      );
}

class _Agreement extends StatelessWidget {
  const _Agreement({
    required this.value,
    required this.onChanged,
    required this.label,
    this.onOpen,
  });

  final bool value;
  final ValueChanged<bool?> onChanged;
  final String label;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Checkbox(value: value, onChanged: onChanged),
        Expanded(
          child: GestureDetector(
            onTap: () => onChanged(!value),
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
        ),
        // 읽을 자리가 없으면 동의는 형식이 된다.
        if (onOpen != null)
          TextButton(
            onPressed: onOpen,
            child: Text(AppLocalizations.of(context).signupView),
          ),
      ],
    );
  }
}

/// 만 나이. 생일이 지나지 않았으면 한 살 뺀다 — frontend와 같은 계산이다.
bool isAtLeast14(DateTime birthDate) {
  final now = DateTime.now();
  var age = now.year - birthDate.year;
  if (now.month < birthDate.month ||
      (now.month == birthDate.month && now.day < birthDate.day)) {
    age--;
  }
  return age >= 14;
}

/// 서버가 받는 형식(YYYY-MM-DD).
String formatDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
