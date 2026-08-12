import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/public_games.dart';

/// 게임 (VN 제외 — VN은 frontend 앱). Studio에서 작가가 공개로 전환한 보드게임이
/// 여기 뜬다. 작업은 비공개가 기본이고, 발행만으로는 오지 않는다.
///
/// 아직 실행은 못 한다: 정의를 받아 돌리는 것은 Unity as a Library 임베드(결정 26)
/// 이후다. 목록이 먼저 있는 이유는, 무엇이 공개돼 있는지 보이지 않으면 공개 전환이
/// 실제로 무슨 일을 하는지 확인할 방법이 없기 때문이다.
class GamesScreen extends ConsumerWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final games = ref.watch(publicGamesProvider);
    final theme = Theme.of(context);

    return SafeArea(
      child: games.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _Notice(
          icon: Icons.cloud_off_outlined,
          text: '목록을 불러오지 못했습니다.',
          action: TextButton(
            onPressed: () => ref.invalidate(publicGamesProvider),
            child: const Text('다시 시도'),
          ),
        ),
        data: (list) {
          if (list.isEmpty) {
            return const _Notice(
              icon: Icons.sports_esports_outlined,
              text: '아직 공개된 게임이 없습니다.',
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(publicGamesProvider),
            child: ListView.separated(
              itemCount: list.length + 1,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                if (i == list.length) {
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      '실행은 Unity 임베드(Phase 3) 이후입니다.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  );
                }
                final game = list[i];
                return ListTile(
                  leading: const Icon(Icons.sports_esports_outlined),
                  title: Text(game.name),
                  subtitle: Text('v${game.version}'),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 56, color: theme.colorScheme.primary),
          const SizedBox(height: 16),
          Text(text, style: theme.textTheme.bodyMedium),
          if (action != null) ...[const SizedBox(height: 8), action!],
        ],
      ),
    );
  }
}
