import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../l10n/app_localizations.dart';
import '../services/reels.dart';
import 'content_notice.dart';

/// Reels 탭 — 공개된 쇼츠를 최신순으로.
///
/// 지금까지 자리표시자였다. studio가 브라우저에서 구워 올린 영상이 여기서 처음 보인다 —
/// 그 전까지는 발행돼도 **보는 길이 없었다.**
class ReelsScreen extends ConsumerWidget {
  const ReelsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final reels = ref.watch(browseReelsProvider);

    return SafeArea(
      child: reels.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(l10n.listLoadFailed),
              TextButton(
                onPressed: () => ref.invalidate(browseReelsProvider),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
        data: (list) {
          if (list.isEmpty) {
            return Center(child: Text(l10n.noReels));
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(browseReelsProvider),
            child: ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final reel = list[i];
                return ListTile(
                  leading: reel.thumbnailUrl == null
                      ? const Icon(Icons.movie_outlined)
                      : CachedNetworkImage(
                          imageUrl: reel.thumbnailUrl!,
                          width: 40,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) =>
                              const Icon(Icons.movie_outlined),
                        ),
                  title: Text(reel.title),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(reelLine(reel, l10n)),
                      ContentNotice(provenance: reel.aiProvenance, dense: true),
                    ],
                  ),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ReelPlayerScreen(reel: reel),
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

/// 목록 한 줄. **길이는 작가 신고값이라** 잰 값처럼 쓰지 않는다 —
/// 어림잡는 표시라는 뜻으로 `약`을 붙인다.
String reelLine(Reel reel, AppLocalizations l10n) {
  final parts = <String>[];
  if (reel.authorNickname.isNotEmpty) parts.add(reel.authorNickname);
  final seconds = reel.declaredDurationSeconds;
  if (seconds != null && seconds > 0) parts.add(l10n.approxSeconds(seconds.round()));
  return parts.join(' · ');
}

/// 쇼츠 재생 — 앱 안에서 본다.
class ReelPlayerScreen extends StatefulWidget {
  const ReelPlayerScreen({super.key, required this.reel});

  final Reel reel;

  @override
  State<ReelPlayerScreen> createState() => _ReelPlayerScreenState();
}

class _ReelPlayerScreenState extends State<ReelPlayerScreen> {
  VideoPlayerController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    final url = widget.reel.videoUrl;
    if (url.isEmpty) {
      setState(() => _failed = true);
      return;
    }
    final controller = VideoPlayerController.networkUrl(Uri.parse(url));
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.play();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
    } catch (_) {
      await controller.dispose();
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = _controller;
    return Scaffold(
      appBar: AppBar(title: Text(widget.reel.title)),
      body: Column(
        children: [
          ContentNotice(provenance: widget.reel.aiProvenance),
          Expanded(
            child: Center(
              child: _failed
                  ? Text(l10n.playFailed)
                  : controller == null
                      ? const CircularProgressIndicator()
                      : AspectRatio(
                          aspectRatio: controller.value.aspectRatio,
                          child: VideoPlayer(controller),
                        ),
            ),
          ),
        ],
      ),
    );
  }
}
