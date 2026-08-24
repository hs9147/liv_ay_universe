import 'package:flutter/material.dart';

import '../services/ai_provenance.dart';

/// 콘텐츠 고지 — 허구 표기와 생성형 AI 표기를 한 자리에서 그린다.
///
/// 두 자리에서 각자 만들면 문구가 갈리고, 표시 문구가 갈리는 것은 표시가 틀리는
/// 것이다. 문구 자체는 [AiProvenance]가 만든다 — 여기서는 어느 문구를 어떤 크기로
/// 놓을지만 정한다.
///
/// - [dense]= true (목록): AI 축만, 근거가 없으면 **아무것도 그리지 않는다**.
///   없는 근거로 라벨을 붙이는 쪽도 틀린 표시다.
/// - [dense]= false (상세·열람): 허구 고지가 **조건 없이** 붙고, 근거가 있는 AI
///   축이 뒤에 이어진다.
class ContentNotice extends StatelessWidget {
  const ContentNotice({super.key, required this.provenance, this.dense = false});

  final AiProvenance provenance;

  /// 목록 행에서는 한 줄에 얹히므로 작게. 상세에서는 조금 크게.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    if (dense && provenance.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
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
              dense ? provenance.listLabel : provenance.detailNotice,
              style: (dense ? theme.textTheme.labelSmall : theme.textTheme.bodySmall)
                  ?.copyWith(color: theme.colorScheme.outline),
            ),
          ),
        ],
      ),
    );
  }
}
