import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../services/ebooks.dart';
import 'content_notice.dart';

/// 전자책 읽기 — 챕터를 순서대로 죽 이어 본다.
///
/// 챕터별로 화면을 나누지 않는다. Studio의 EPUB 내보내기도 챕터를 한 파일 안에서
/// 순서대로 이어 붙이고(`buildEpub`), 여기서 페이지 넘김 UI를 새로 만들면 그 둘이
/// "몇 장인가"에 대해 다른 답을 낼 여지가 생긴다. 지금은 스크롤 하나로 충분하다.
class EbookReaderScreen extends ConsumerWidget {
  const EbookReaderScreen({super.key, required this.contentId});

  final String contentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final page = ref.watch(ebookProvider(contentId));

    return Scaffold(
      appBar: AppBar(title: Text(page.value?.book.title ?? l10n.tabEbooks)),
      body: page.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        // 비공개 책은 서버가 404로 답한다. "없다"고도 "비공개다"라고도 말하지 않는다
        // — 둘을 가르는 순간 존재가 새어 나간다(작품 페이지와 같은 판단).
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(l10n.ebookLoadFailed),
              TextButton(
                onPressed: () => ref.invalidate(ebookProvider(contentId)),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
        data: (data) => _Body(page: data),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.page});

  final EbookPage page;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final book = page.book;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(book.title, style: theme.textTheme.headlineSmall),
        if (book.authorNickname.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(book.authorNickname, style: theme.textTheme.bodySmall),
        ],
        ContentNotice(provenance: book.aiProvenance),
        if (book.synopsis.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(book.synopsis, style: theme.textTheme.bodyMedium),
        ],
        for (final chapter in page.chapters) ...[
          const Divider(height: 32),
          if (chapter.title.isNotEmpty)
            Text(chapter.title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(chapter.text, style: theme.textTheme.bodyMedium),
        ],
      ],
    );
  }
}
