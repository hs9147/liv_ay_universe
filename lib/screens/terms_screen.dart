import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../l10n/app_localizations.dart';

/// 약관·개인정보 처리방침 조회.
///
/// 본문은 앱에 넣지 않고 받아 온다 — 약관은 앱 배포와 무관하게 바뀌고, 넣어 두면
/// 스토어 심사를 기다리는 동안 동의 화면이 옛 문서를 보여준다.
///
/// **frontend와 같은 문서를 본다** (`cho-fam.web.app/liv-ay/…`). 총괄 확정 2026-08의
/// "동일 구성"이 여기서 실질이 된다 — 두 앱이 다른 문서에 동의를 받으면 동의 기준이
/// 갈린다.
class TermsScreen extends StatefulWidget {
  const TermsScreen({super.key, required this.type});

  /// 'terms' | 'privacy'
  final String type;

  @override
  State<TermsScreen> createState() => _TermsScreenState();
}

class _TermsScreenState extends State<TermsScreen> {
  String? _body;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    // didChangeDependencies가 아니라 여기서 부르되 locale은 프레임 뒤에 읽는다 —
    // initState 시점에는 Localizations가 아직 없다.
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetch());
  }

  Future<void> _fetch() async {
    final locale = Localizations.localeOf(context).languageCode;
    final sub = locale == 'ko' ? '' : '$locale/';
    final url = 'https://cho-fam.web.app/liv-ay/$sub${widget.type}.html';
    try {
      final res = await http.get(Uri.parse(url));
      if (res.statusCode == 200 && mounted) {
        setState(() {
          _body = res.body;
          _loading = false;
        });
        return;
      }
    } catch (_) {
      // 못 받아도 화면은 끝난다 — 아래에서 "지금 볼 수 없다"고 말한다. 조용히
      // 빈 화면으로 두면 동의를 눌러야 하는 사람이 무엇에 동의하는지 모른다.
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = widget.type == 'privacy' ? l10n.privacyTitle : l10n.termsTitle;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _body == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(l10n.termsLoadFailed, textAlign: TextAlign.center),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  // HTML을 렌더링하지 않고 태그만 걷어낸다. 약관은 읽을 수 있으면
                  // 되고, HTML 렌더러를 하나 더 들이는 것은 이 화면 하나에 과하다.
                  child: Text(_stripHtml(_body!)),
                ),
    );
  }
}

/// 태그와 흔한 엔티티만 걷어낸다. 완전한 파서가 아니다 — 약관 문서는 우리가 쓰는
/// 것이라 구조를 안다.
String _stripHtml(String html) => html
    .replaceAll(RegExp(r'<script[^>]*>[\s\S]*?</script>', caseSensitive: false), '')
    .replaceAll(RegExp(r'<style[^>]*>[\s\S]*?</style>', caseSensitive: false), '')
    .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
    .replaceAll(RegExp(r'</(p|div|h[1-6]|li)>', caseSensitive: false), '\n')
    .replaceAll(RegExp(r'<[^>]+>'), '')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();
