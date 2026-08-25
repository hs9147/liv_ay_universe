import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../services/api_client.dart';
import '../services/comics.dart';
import '../services/ebooks.dart';
import '../services/public_games.dart' show universeApiProvider;
import '../services/reels.dart';

/// 내 발행물 — 공개 전환을 **여기서만** 한다(발행 ≠ 공개, VN의 결정 28을 universe에
/// 옮긴 것). Studio는 발행까지만 하고, 읽히게 할지는 작가가 여기서 정한다.
///
/// 전에는 전자책만 있었다. 웹툰·쇼츠는 발행되고 서버에 공개 전환 API도 있었는데
/// **켤 자리가 앱에 없어서**, 작가가 낸 웹툰·쇼츠는 사실상 영원히 비공개였다.
///
/// 공개 여부와 상관없이 전부 보인다 — 스위치를 켤 자리이지, 이미 공개된 것만
/// 보여주는 자리가 아니다.
class MyWorksScreen extends StatelessWidget {
  const MyWorksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.myPublications),
          bottom: TabBar(tabs: [
            Tab(text: l10n.tabEbooks),
            Tab(text: l10n.tabComics),
            Tab(text: l10n.tabReels),
          ]),
        ),
        body: const TabBarView(
          children: [_EbookShelf(), _ComicShelf(), _ReelShelf()],
        ),
      ),
    );
  }
}

/// 한 줄에 필요한 것만. 셋의 모델이 달라도 여기서 하는 일은 같다 —
/// 제목을 보이고, 스위치를 켜고, 켠 것을 서버에 알린다.
class _Entry {
  const _Entry({
    required this.contentId,
    required this.title,
    required this.subtitle,
    required this.isPublic,
  });

  final String contentId;
  final String title;
  final String subtitle;
  final bool isPublic;
}

typedef _SetVisibility = Future<void> Function(ApiClient, String, bool);

class _Shelf extends ConsumerStatefulWidget {
  const _Shelf({
    required this.entries,
    required this.reload,
    required this.setVisibility,
    required this.emptyText,
  });

  final AsyncValue<List<_Entry>> entries;
  final VoidCallback reload;
  final _SetVisibility setVisibility;
  final String emptyText;

  @override
  ConsumerState<_Shelf> createState() => _ShelfState();
}

class _ShelfState extends ConsumerState<_Shelf> {
  String? _flipping;

  Future<void> _flip(_Entry entry, bool next) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _flipping = entry.contentId);
    try {
      await widget.setVisibility(
          ref.read(universeApiProvider), entry.contentId, next);
      widget.reload();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.changeFailed)));
      }
    } finally {
      if (mounted) setState(() => _flipping = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return widget.entries.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(l10n.listLoadFailed),
            TextButton(onPressed: widget.reload, child: Text(l10n.retry)),
          ],
        ),
      ),
      data: (list) {
        if (list.isEmpty) return Center(child: Text(widget.emptyText));
        return ListView.separated(
          itemCount: list.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final entry = list[i];
            return SwitchListTile(
              title: Text(entry.title),
              subtitle: Text(entry.subtitle),
              value: entry.isPublic,
              onChanged: _flipping == null ? (v) => _flip(entry, v) : null,
            );
          },
        );
      },
    );
  }
}

class _EbookShelf extends ConsumerWidget {
  const _EbookShelf();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return _Shelf(
      entries: ref.watch(myBooksProvider).whenData((list) => [
            for (final b in list)
              _Entry(
                contentId: b.book.contentId,
                title: b.book.title,
                subtitle: l10n.chapterCount(b.book.chapterCount),
                isPublic: b.isPublic,
              ),
          ]),
      reload: () => ref.invalidate(myBooksProvider),
      setVisibility: setEbookVisibility,
      emptyText: l10n.noStudioBooks,
    );
  }
}

class _ComicShelf extends ConsumerWidget {
  const _ComicShelf();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return _Shelf(
      entries: ref.watch(myComicsProvider).whenData((list) => [
            for (final c in list)
              _Entry(
                contentId: c.comic.contentId,
                title: c.comic.title,
                subtitle: l10n.pageCount(c.comic.pageCount),
                isPublic: c.isPublic,
              ),
          ]),
      reload: () => ref.invalidate(myComicsProvider),
      setVisibility: setComicVisibility,
      emptyText: l10n.noStudioComics,
    );
  }
}

class _ReelShelf extends ConsumerWidget {
  const _ReelShelf();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return _Shelf(
      entries: ref.watch(myReelsProvider).whenData((list) => [
            for (final r in list)
              _Entry(
                contentId: r.reel.contentId,
                title: r.reel.title,
                // 길이는 작가 신고값이라 어림잡는 말로 적는다.
                subtitle: r.reel.declaredDurationSeconds == null
                    ? ''
                    : l10n.approxSeconds(
                        r.reel.declaredDurationSeconds!.round()),
                isPublic: r.isPublic,
              ),
          ]),
      reload: () => ref.invalidate(myReelsProvider),
      setVisibility: setReelVisibility,
      emptyText: l10n.noStudioReels,
    );
  }
}
