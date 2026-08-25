import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/game_host.dart';

/// 게임 실행 화면 (결정 26 — Unity as a Library 네이티브 임베드).
///
/// **여기는 Unity를 그리지 않는다.** Unity는 네이티브가 자기 화면(Android는 전용
/// Activity, iOS는 UnityFramework 뷰)으로 전면에 띄운다. PlatformView로 Flutter
/// 위젯 트리 안에 넣으면 합성 비용이 붙어 "native 앱과 성능 차이 없어야 한다"는 결정
/// 26을 못 지킨다.
///
/// 그래서 이 화면이 하는 일은 셋뿐이다:
/// - 띄우는 동안 무슨 일이 일어나는지 말한다
/// - 못 떴으면 **사유를 그대로** 보여준다 (30초 타임아웃으로 뭉개지 않는 것이 F2였다)
/// - 게임이 내려오면(quit) 목록으로 돌려보낸다
class GamePlayScreen extends ConsumerStatefulWidget {
  const GamePlayScreen({super.key, required this.gameId, required this.name});

  final String gameId;
  final String name;

  @override
  ConsumerState<GamePlayScreen> createState() => _GamePlayScreenState();
}

class _GamePlayScreenState extends ConsumerState<GamePlayScreen> {
  StreamSubscription<GameHostEvent>? _sub;

  /// 못 뜬 사유. null이면 아직 띄우는 중이거나 떠 있다.
  String? _failure;

  /// ready를 받았는가. 받았다면 Unity가 전면에 있고 이 화면은 그 뒤에 있다.
  bool _running = false;

  @override
  void initState() {
    super.initState();
    // 구독을 launch보다 먼저 건다. GameBridge는 실패를 즉시 보내므로(F2), 뒤에 걸면
    // 그 사이에 온 error를 놓치고 영원히 로딩으로 남는다.
    _sub = ref.read(gameHostProvider).events.listen(_onEvent);
    _launch();
  }

  Future<void> _launch() async {
    try {
      await ref.read(gameHostProvider).launch(widget.gameId);
    } on GameHostUnavailable catch (e) {
      if (mounted) setState(() => _failure = e.reason);
    }
  }

  void _onEvent(GameHostEvent event) {
    if (!mounted) return;
    switch (event.type) {
      case GameHostEventType.ready:
        setState(() => _running = true);
      case GameHostEventType.error:
        // 서버가 준 사유를 그대로 싣는다. 여기서 "게임을 열지 못했습니다"로 덮으면
        // F2가 되살린 구분(401/404/422)이 다시 사라진다.
        setState(() => _failure = event.message);
      case GameHostEventType.quit:
        Navigator.of(context).maybePop();
      case GameHostEventType.unknown:
        setState(() => _failure = event.message);
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    // 화면을 벗어나면 게임도 내린다. 뒤로 가기로 나갔는데 Unity가 살아 있으면
    // 다음 실행이 "이미 떠 있는 게임 대체"가 되어 로딩이 두 번 돈다.
    ref.read(gameHostProvider).quit();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _failure != null
              ? _Failure(reason: _failure!, onRetry: _retry)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 16),
                    Text(
                      _running ? '게임이 실행 중입니다.' : '게임을 여는 중입니다…',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  void _retry() {
    setState(() {
      _failure = null;
      _running = false;
    });
    _launch();
  }
}

class _Failure extends StatelessWidget {
  const _Failure({required this.reason, required this.onRetry});

  final String reason;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.error_outline, size: 56, color: theme.colorScheme.error),
        const SizedBox(height: 16),
        Text('게임을 열지 못했습니다.', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        // 사유를 접지 않는다. 서버가 준 문구가 그대로 보여야 무엇이 막았는지 안다.
        Text(
          reason,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        TextButton(onPressed: onRetry, child: const Text('다시 시도')),
      ],
    );
  }
}
