import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../services/society_worlds.dart';

/// 세계 페이지 — society의 세계·궤도·지금 열린 연결 (첫 세계 리모델 초안 §6 #8).
///
/// **서버가 준 것만 그린다.** `main`은 현실과 이어진 세계지만, 여기서 그 사실을
/// 덧붙이거나 다른 출처를 섞지 않는다. 열림·다음 변화 시각도 서버가 계산한 값이다.
class WorldsScreen extends ConsumerStatefulWidget {
  const WorldsScreen({super.key});

  @override
  ConsumerState<WorldsScreen> createState() => _WorldsScreenState();
}

class _WorldsScreenState extends ConsumerState<WorldsScreen> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // 남은 시간을 분 단위로 갱신한다. 어느 연결의 변화 시각이 지났으면 열림
    // 상태가 낡은 것이니 다시 받는다.
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      final worlds = ref.read(worldsProvider).value ?? const [];
      final now = DateTime.now();
      final passed = worlds.any(
        (w) => w.links.any(
          (l) => l.nextChange != null && !l.nextChange!.isAfter(now),
        ),
      );
      if (passed) {
        ref.invalidate(worldsProvider);
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final worlds = ref.watch(worldsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.worldsTitle)),
      body: worlds.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(l10n.listLoadFailed),
              TextButton(
                onPressed: () => ref.invalidate(worldsProvider),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
        data: (list) {
          if (list.isEmpty) return Center(child: Text(l10n.noWorlds));
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(worldsProvider),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SizedBox(height: 220, child: _OrbitView(worlds: list)),
                for (final w in list) _WorldCard(world: w),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// 남은 시간을 짧게. 분은 올림한다 — "0분 후"를 보이지 않으려고.
String formatCountdown(AppLocalizations l10n, Duration d) {
  final minutes = max(1, (d.inSeconds + 59) ~/ 60);
  final days = minutes ~/ (60 * 24);
  final hours = (minutes ~/ 60) % 24;
  if (days > 0) return l10n.durDaysHours(days, hours);
  if (hours > 0) return l10n.durHoursMinutes(hours, minutes % 60);
  return l10n.durMinutes(minutes);
}

String _rate(double r) =>
    r == r.roundToDouble() ? r.toInt().toString() : r.toString();

class _WorldCard extends StatelessWidget {
  const _WorldCard({required this.world});

  final SocietyWorld world;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final clock = world.clock;

    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(world.name, style: theme.textTheme.titleMedium),
            if (world.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(world.description),
            ],
            if (clock != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.schedule, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      [
                        l10n.clockMode(clock.mode),
                        '×${_rate(clock.rate)}',
                        if (clock.nowWorld != null)
                          l10n.worldNow(clock.nowWorld!),
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
            if (world.places.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(l10n.worldPlaces, style: theme.textTheme.labelLarge),
              for (final p in world.places)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.place_outlined),
                  title: Text(p.name),
                  subtitle: Text(
                    [
                      if (p.location != null) p.location!,
                      if (p.description.isNotEmpty) p.description,
                    ].join(' · '),
                  ),
                ),
            ],
            if (world.links.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(l10n.worldLinks, style: theme.textTheme.labelLarge),
              for (final link in world.links) _LinkTile(link: link),
            ],
          ],
        ),
      ),
    );
  }
}

class _LinkTile extends StatelessWidget {
  const _LinkTile({required this.link});

  final WorldLink link;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = link.open
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).disabledColor;

    final String state;
    if (link.orbit == null) {
      state = l10n.linkAlwaysOpen;
    } else if (link.nextChange == null) {
      state = link.open ? l10n.linkOpen : l10n.linkClosed;
    } else {
      final left = formatCountdown(
        l10n,
        link.nextChange!.difference(DateTime.now()),
      );
      state = link.open
          ? '${l10n.linkOpen} · ${l10n.linkClosesIn(left)}'
          : '${l10n.linkClosed} · ${l10n.linkOpensIn(left)}';
    }

    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(link.open ? Icons.link : Icons.link_off, color: color),
      title: Text('${link.from} ${link.oneWay ? '→' : '↔'} ${link.to}'),
      subtitle: Text(
        [
          state,
          if (link.movement) l10n.linkMovement,
          if (link.messaging) l10n.linkMessaging,
          if (link.hold) l10n.linkHold,
        ].join(' · '),
      ),
    );
  }
}

/// 세계를 원 위에 늘어놓고 연결을 선으로 잇는다. 열린 연결만 굵고 진하게.
class _OrbitView extends StatelessWidget {
  const _OrbitView({required this.worlds});

  final List<SocietyWorld> worlds;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CustomPaint(
      painter: _OrbitPainter(
        worlds: worlds,
        open: scheme.primary,
        closed: scheme.outlineVariant,
        node: scheme.secondaryContainer,
        label: Theme.of(
          context,
        ).textTheme.labelSmall!.copyWith(color: scheme.onSurface),
      ),
    );
  }
}

class _OrbitPainter extends CustomPainter {
  _OrbitPainter({
    required this.worlds,
    required this.open,
    required this.closed,
    required this.node,
    required this.label,
  });

  final List<SocietyWorld> worlds;
  final Color open;
  final Color closed;
  final Color node;
  final TextStyle label;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = min(size.width, size.height) / 2 - 28;
    final pos = <String, Offset>{};
    for (var i = 0; i < worlds.length; i++) {
      final a = -pi / 2 + 2 * pi * i / worlds.length;
      pos[worlds[i].name] = worlds.length == 1
          ? center
          : center + Offset(cos(a), sin(a)) * radius;
    }

    // 연결은 서버가 준 것만. 목록에 없는 세계로 가는 선은 그리지 않는다.
    for (final w in worlds) {
      for (final l in w.links) {
        final a = pos[l.from], b = pos[l.to];
        if (a == null || b == null) continue;
        canvas.drawLine(
          a,
          b,
          Paint()
            ..color = l.open ? open : closed
            ..strokeWidth = l.open ? 3 : 1,
        );
      }
    }

    for (final e in pos.entries) {
      canvas.drawCircle(e.value, 18, Paint()..color = node);
      final tp = TextPainter(
        text: TextSpan(text: e.key, style: label),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: 80);
      tp.paint(canvas, e.value + Offset(-tp.width / 2, 20));
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter old) =>
      old.worlds != worlds ||
      old.open != open ||
      old.closed != closed ||
      old.node != node;
}
