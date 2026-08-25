import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../services/comics.dart';
import 'content_notice.dart';

/// 웹툰 읽기 — **레이아웃이 읽는 방식을 정한다.**
///
/// 작가가 studio에서 고른 값(`webtoon` | `comics`)이 그대로 온다. 웹툰은 세로로
/// 이어 보고, 코믹스는 한 장씩 넘긴다 — 그 둘을 한 가지로 보여 주면 작가가 고른
/// 의미가 사라진다.
class ComicReaderScreen extends ConsumerWidget {
  const ComicReaderScreen({super.key, required this.contentId});

  final String contentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final page = ref.watch(comicProvider(contentId));

    return Scaffold(
      appBar: AppBar(
        title: Text(page.value?.comic.title ?? ''),
      ),
      body: page.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        // 비공개·없는 작품은 서버가 404로 답한다 — 존재를 확인시켜 주지 않는다.
        error: (e, _) => Center(child: Text(l10n.workLoadFailed)),
        data: (data) {
          if (data.pages.isEmpty) {
            return Center(child: Text(l10n.noPages));
          }
          return Column(
            children: [
              ContentNotice(provenance: data.comic.aiProvenance),
              Expanded(
                child: data.comic.layout == 'comics'
                    ? _PageFlip(pages: data.pages)
                    : _VerticalScroll(pages: data.pages),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 세로 이어보기 — 웹툰의 기본 읽기.
class _VerticalScroll extends StatelessWidget {
  const _VerticalScroll({required this.pages});

  final List<String> pages;

  @override
  Widget build(BuildContext context) => ListView.builder(
        itemCount: pages.length,
        itemBuilder: (_, i) => _Page(url: pages[i]),
      );
}

/// 한 장씩 넘기기 — 코믹스.
class _PageFlip extends StatelessWidget {
  const _PageFlip({required this.pages});

  final List<String> pages;

  @override
  Widget build(BuildContext context) => PageView.builder(
        itemCount: pages.length,
        itemBuilder: (_, i) => Center(child: _Page(url: pages[i])),
      );
}

class _Page extends StatelessWidget {
  const _Page({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) => CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.fitWidth,
        width: double.infinity,
        placeholder: (_, __) => const SizedBox(
          height: 240,
          child: Center(child: CircularProgressIndicator()),
        ),
        // 한 장이 안 와도 나머지는 읽힌다 — 빈 화면 대신 그 자리만 비운다.
        errorWidget: (_, __, ___) => const SizedBox(
          height: 240,
          child: Center(child: Icon(Icons.broken_image_outlined)),
        ),
      );
}
