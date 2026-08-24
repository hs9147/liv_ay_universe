import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/ebooks.dart';
import 'ai_provenance_label.dart';
import 'ebook_reader_screen.dart';

/// Books 탭 — 공개된 전자책을 최신순으로 (총괄 확정 2026-08).
///
/// 지금까지 이 탭은 자리표시자였다. studio가 만든 전자책이 여기서 처음 읽힌다 —
/// 이 화면이 studio 산출물과 universe를 잇는 첫 번째 실제 연결이다.
///
/// 웹툰·코믹스는 아직 여기 없다. 그쪽 산출물은 텍스트가 아니라 이미지·구성이라
/// D-f(서버 렌더 vs 클라 업로드)가 정해져야 한다 — 전자책은 그 결정이 필요 없었다.
class BooksScreen extends ConsumerWidget {
  const BooksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final books = ref.watch(browseEbooksProvider);

    return SafeArea(
      child: books.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('목록을 불러오지 못했습니다.'),
              TextButton(
                onPressed: () => ref.invalidate(browseEbooksProvider),
                child: const Text('다시 시도'),
              ),
            ],
          ),
        ),
        data: (list) {
          if (list.isEmpty) {
            return const Center(child: Text('아직 공개된 전자책이 없습니다.'));
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(browseEbooksProvider),
            child: ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final book = list[i];
                return ListTile(
                  leading: book.thumbnailUrl == null
                      ? const Icon(Icons.menu_book_outlined)
                      : Image.network(
                          book.thumbnailUrl!,
                          width: 40,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(Icons.menu_book_outlined),
                        ),
                  title: Text(book.title),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_line(book)),
                      AiProvenanceLabel(provenance: book.aiProvenance, dense: true),
                    ],
                  ),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => EbookReaderScreen(contentId: book.contentId),
                  )),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

String _line(Ebook book) {
  final parts = <String>[];
  if (book.authorNickname.isNotEmpty) parts.add(book.authorNickname);
  parts.add('${book.chapterCount}장');
  return parts.join(' · ');
}
