import 'package:flutter/material.dart';

import '../services/ai_provenance.dart';

/// 생성형 AI 산출물 표시 — 목록·상세가 같은 것을 그린다.
///
/// 두 자리에서 각자 만들면 문구가 갈리고, 표시 문구가 갈리는 것은 표시가 틀리는
/// 것이다. **근거가 없으면 아무것도 그리지 않는다** — 없는 근거로 라벨을 붙이는 쪽도
/// 틀린 표시다.
class AiProvenanceLabel extends StatelessWidget {
  const AiProvenanceLabel({super.key, required this.provenance, this.dense = false});

  final AiProvenance provenance;

  /// 목록 행에서는 한 줄에 얹히므로 작게. 상세에서는 조금 크게.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    if (provenance.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(top: dense ? 2 : 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome_outlined,
              size: dense ? 12 : 16, color: theme.colorScheme.outline),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              provenance.label,
              style: (dense ? theme.textTheme.labelSmall : theme.textTheme.bodySmall)
                  ?.copyWith(color: theme.colorScheme.outline),
            ),
          ),
        ],
      ),
    );
  }
}
