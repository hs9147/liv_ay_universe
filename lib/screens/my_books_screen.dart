import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../services/ebooks.dart';
import '../services/public_games.dart' show universeApiProvider;

/// 내 서재 — 공개 전환을 **여기서만** 한다(발행 ≠ 공개, VN의 결정 28을 universe에
/// 옮긴 것). Studio는 발행까지만 하고, 읽히게 할지는 작가가 여기서 정한다.
///
/// 공개 여부와 상관없이 전부 보인다 — 스위치를 켤 자리이지, 이미 공개된 것만
/// 보여주는 자리가 아니다.
class MyBooksScreen extends ConsumerStatefulWidget {
  const MyBooksScreen({super.key});

  @override
  ConsumerState<MyBooksScreen> createState() => _MyBooksScreenState();
}

class _MyBooksScreenState extends ConsumerState<MyBooksScreen> {
  String? _flipping;

  Future<void> _flip(MyBook book, bool next) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _flipping = book.book.contentId);
    try {
      await setEbookVisibility(ref.read(universeApiProvider), book.book.contentId, next);
      ref.invalidate(myBooksProvider);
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
    final books = ref.watch(myBooksProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.myLibrary)),
      body: books.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(l10n.listLoadFailed),
              TextButton(
                onPressed: () => ref.invalidate(myBooksProvider),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
        data: (list) {
          if (list.isEmpty) {
            return Center(child: Text(l10n.noStudioBooks));
          }
          return ListView.separated(
            itemCount: list.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final book = list[i];
              return SwitchListTile(
                title: Text(book.book.title),
                subtitle: Text(l10n.chapterCount(book.book.chapterCount)),
                value: book.isPublic,
                onChanged: _flipping == null ? (v) => _flip(book, v) : null,
              );
            },
          );
        },
      ),
    );
  }
}
