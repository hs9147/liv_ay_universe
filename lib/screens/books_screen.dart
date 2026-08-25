import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../services/comics.dart';
import '../services/ebooks.dart';
import 'comic_reader_screen.dart';
import 'content_notice.dart';
import 'ebook_reader_screen.dart';

/// Books 탭 — 전자책과 웹툰이 나란히 선다.
///
/// **한 목록으로 섞지 않는다.** 읽는 방식이 다르다 — 전자책은 장을 넘기고 웹툰은
/// 이어 본다. 섞으면 무엇을 여는지 눌러 봐야 알게 된다.
///
/// D-f(서버 렌더 대 클라이언트 업로드)가 해소되면서(총괄 2026-08) 웹툰이 들어왔다.
/// studio가 브라우저에서 페이지를 구워 올리고, 여기서 읽힌다.
class BooksScreen extends StatelessWidget {
  const BooksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DefaultTabController(
      length: 2,
      child: SafeArea(
        child: Column(
          children: [
            TabBar(tabs: [Tab(text: l10n.tabEbooks), Tab(text: l10n.tabComics)]),
            const Expanded(
              child: TabBarView(children: [_EbookShelf(), _ComicShelf()]),
            ),
          ],
        ),
      ),
    );
  }
}

class _EbookShelf extends ConsumerWidget {
  const _EbookShelf();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final books = ref.watch(browseEbooksProvider);

    return SizedBox.expand(
      child: books.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(l10n.listLoadFailed),
              TextButton(
                onPressed: () => ref.invalidate(browseEbooksProvider),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
        data: (list) {
          if (list.isEmpty) {
            return Center(child: Text(l10n.noEbooks));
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
                      Text(_line(book, l10n)),
                      ContentNotice(provenance: book.aiProvenance, dense: true),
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

class _ComicShelf extends ConsumerWidget {
  const _ComicShelf();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final comics = ref.watch(browseComicsProvider);

    return SizedBox.expand(
      child: comics.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(l10n.listLoadFailed),
              TextButton(
                onPressed: () => ref.invalidate(browseComicsProvider),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
        data: (list) {
          if (list.isEmpty) {
            return Center(child: Text(l10n.noComics));
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(browseComicsProvider),
            child: ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final comic = list[i];
                return ListTile(
                  leading: comic.thumbnailUrl == null
                      ? const Icon(Icons.auto_stories_outlined)
                      : Image.network(
                          comic.thumbnailUrl!,
                          width: 40,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              const Icon(Icons.auto_stories_outlined),
                        ),
                  title: Text(comic.title),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(comicLine(comic, l10n)),
                      ContentNotice(provenance: comic.aiProvenance, dense: true),
                    ],
                  ),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ComicReaderScreen(contentId: comic.contentId),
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

String comicLine(Comic comic, AppLocalizations l10n) {
  final parts = <String>[];
  if (comic.authorNickname.isNotEmpty) parts.add(comic.authorNickname);
  parts.add(l10n.pageCount(comic.pageCount));
  return parts.join(' · ');
}

String _line(Ebook book, AppLocalizations l10n) {
  final parts = <String>[];
  if (book.authorNickname.isNotEmpty) parts.add(book.authorNickname);
  parts.add(l10n.chapterCount(book.chapterCount));
  return parts.join(' · ');
}
