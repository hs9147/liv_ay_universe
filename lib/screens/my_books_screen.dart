import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    setState(() => _flipping = book.book.contentId);
    try {
      await setEbookVisibility(ref.read(universeApiProvider), book.book.contentId, next);
      ref.invalidate(myBooksProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('바꾸지 못했습니다.')));
      }
    } finally {
      if (mounted) setState(() => _flipping = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final books = ref.watch(myBooksProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('내 서재')),
      body: books.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('목록을 불러오지 못했습니다.'),
              TextButton(
                onPressed: () => ref.invalidate(myBooksProvider),
                child: const Text('다시 시도'),
              ),
            ],
          ),
        ),
        data: (list) {
          if (list.isEmpty) {
            return const Center(child: Text('Studio에서 보낸 전자책이 없습니다.'));
          }
          return ListView.separated(
            itemCount: list.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final book = list[i];
              return SwitchListTile(
                title: Text(book.book.title),
                subtitle: Text('${book.book.chapterCount}장'),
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
