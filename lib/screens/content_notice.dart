import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/ai_provenance.dart';

/// 콘텐츠 고지 — 허구 표기와 생성형 AI 표기를 한 자리에서 그린다.
///
/// 두 자리에서 각자 만들면 문구가 갈리고, 표시 문구가 갈리는 것은 표시가 틀리는
/// 것이다. **어느 문장을 낼지 정하는 규칙은 여기 하나뿐이고**, 문구 자체는 지역화
/// 계층이 갖는다([AppLocalizations]) — 규칙이 언어마다 한 벌씩 생기면 한쪽만 고쳐도
/// 아무 데서도 티가 나지 않는다.
///
/// - [dense]= true (목록): AI 축만, 근거가 없으면 **아무것도 그리지 않는다**.
///   없는 근거로 라벨을 붙이는 쪽도 틀린 표시다.
/// - [dense]= false (상세·열람): 허구 고지가 **조건 없이** 붙고, 근거가 있으면
///   이미지 축이 그 문장에 이어진다.
class ContentNotice extends StatelessWidget {
  const ContentNotice({super.key, required this.provenance, this.dense = false});

  final AiProvenance provenance;

  /// 목록 행에서는 한 줄에 얹히므로 작게. 상세에서는 조금 크게.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    if (dense && provenance.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final text = dense
        ? l10n.contentNoticeAiImagesShort
        : (provenance.images
            ? l10n.contentNoticeFictionWithAiImages
            : l10n.contentNoticeFiction);

    return Padding(
      padding: EdgeInsets.only(top: dense ? 2 : 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // 목록 줄은 AI 축만 말하므로 AI 아이콘, 상세는 허구 고지를 포함한
          // 일반 고지라 정보 아이콘.
          Icon(dense ? Icons.auto_awesome_outlined : Icons.info_outline,
              size: dense ? 12 : 16, color: theme.colorScheme.outline),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              style: (dense ? theme.textTheme.labelSmall : theme.textTheme.bodySmall)
                  ?.copyWith(color: theme.colorScheme.outline),
            ),
          ),
        ],
      ),
    );
  }
}
