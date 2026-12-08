import 'package:chaerok/core/design_system/chaerok_colors.dart';
import 'package:chaerok/core/design_system/chaerok_radius.dart';
import 'package:chaerok/core/design_system/chaerok_spacing.dart';
import 'package:chaerok/core/design_system/chaerok_typography.dart';
import 'package:flutter/material.dart';

/// 「역사·유적」 배지 (Figma `Badge/역사·유적`).
///
/// 유적지 전용 모드 대상 장소를 표시한다. 장소 상세 시트의 사진 위, 채록길·홈의
/// 장소 카드 등 여러 화면에서 같이 쓴다.
class ChaerokHeritageBadge extends StatelessWidget {
  const ChaerokHeritageBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        ChaerokSpacing.xs,
        ChaerokSpacing.xxs,
        10,
        ChaerokSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: ChaerokColors.primaryDark,
        borderRadius: BorderRadius.circular(ChaerokRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.account_balance, size: 12, color: Colors.white),
          const SizedBox(width: ChaerokSpacing.xxs),
          Text(
            '역사·유적',
            style: ChaerokTypography.caption.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
