import 'package:chaerok/core/design_system/chaerok_colors.dart';
import 'package:chaerok/core/design_system/chaerok_radius.dart';
import 'package:chaerok/core/design_system/chaerok_spacing.dart';
import 'package:chaerok/core/design_system/chaerok_typography.dart';
import 'package:flutter/material.dart';

/// 방문 인증 안내(다음 장소 · 자유 촬영)에 공통으로 쓰이는 테두리 카드
/// 컨테이너. 채록길 탭·홈 화면이 공유한다.
class GuidanceCard extends StatelessWidget {
  const GuidanceCard({
    super.key,
    required this.title,
    required this.child,
    this.titleTrailing,
  });

  final String title;
  final Widget child;

  /// 제목 옆에 붙일 위젯(예: 「역사·유적」 배지).
  final Widget? titleTrailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(ChaerokSpacing.lg),
      decoration: BoxDecoration(
        color: ChaerokColors.surface,
        borderRadius: BorderRadius.circular(ChaerokRadius.md),
        border: Border.all(color: ChaerokColors.primary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(title, style: ChaerokTypography.caption),
              if (titleTrailing != null) ...[
                const SizedBox(width: ChaerokSpacing.xs),
                titleTrailing!,
              ],
            ],
          ),
          const SizedBox(height: ChaerokSpacing.xxs),
          child,
        ],
      ),
    );
  }
}
