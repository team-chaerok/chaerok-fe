import 'package:chaerok/core/design_system/chaerok_colors.dart';
import 'package:chaerok/core/design_system/chaerok_radius.dart';
import 'package:chaerok/core/design_system/chaerok_spacing.dart';
import 'package:chaerok/core/design_system/chaerok_typography.dart';
import 'package:chaerok/shared/widgets/chaerok_button.dart';
import 'package:flutter/material.dart';

/// 유적지 상세 시트에서 쓰는 필름롤 방문 정보와 동작.
///
/// 필름롤 코스 장소로 시트를 열 때만 넘긴다. 방문 인증 게이트와 카메라 이동은
/// 시트를 연 화면이 담당하므로, 시트는 콜백만 부른다.
class HeritageVisitInfo {
  const HeritageVisitInfo({
    required this.isVisited,
    required this.photoCount,
    this.visitedAt,
    this.onVerifyVisit,
    this.onOpenCamera,
  });

  final bool isVisited;
  final DateTime? visitedAt;
  final int photoCount;

  /// 방문 인증 시도(위치 게이트 → 카메라). 방문 전에만 쓴다.
  final VoidCallback? onVerifyVisit;

  /// 인증한 장소에서 자유 촬영. 필름이 남지 않았으면 null이다.
  final VoidCallback? onOpenCamera;
}

/// 방문 기록 카드 (Figma F-02 / F-03 `방문 기록 카드`).
///
/// 역사 엽서 줄은 엽서 생성 방식이 정해지지 않아(추후 논의) 넣지 않았다.
class HeritageVisitRecordCard extends StatelessWidget {
  const HeritageVisitRecordCard({super.key, required this.visit});

  final HeritageVisitInfo visit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: ChaerokSpacing.md,
        vertical: ChaerokSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: ChaerokColors.background,
        borderRadius: BorderRadius.circular(ChaerokRadius.lg),
        border: Border.all(color: ChaerokColors.border),
      ),
      child: Column(
        children: [
          _RecordRow(
            icon: visit.isVisited ? Icons.check_circle : Icons.place,
            iconColor: visit.isVisited
                ? ChaerokColors.primary
                : ChaerokColors.textSecondary,
            label: '방문 인증',
            value: visit.isVisited
                ? _visitedLabel(visit.visitedAt)
                : '아직 인증하지 않았어요',
            highlightValue: visit.isVisited,
          ),
          const Divider(height: 1, color: ChaerokColors.border),
          _RecordRow(
            icon: Icons.photo_camera,
            iconColor: ChaerokColors.textSecondary,
            label: '필름롤 기록',
            value: visit.isVisited && visit.photoCount > 0
                ? '사진 ${visit.photoCount}장'
                : '필름롤 코스에 포함',
          ),
        ],
      ),
    );
  }

  static String _visitedLabel(DateTime? at) {
    if (at == null) return '완료';
    final hour = at.hour.toString().padLeft(2, '0');
    final minute = at.minute.toString().padLeft(2, '0');
    return '${at.month}월 ${at.day}일 $hour:$minute 완료';
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    this.highlightValue = false,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final bool highlightValue;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ChaerokSpacing.sm),
      child: Row(
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: ChaerokTypography.bodyMedium)),
          Text(
            value,
            style: ChaerokTypography.caption.copyWith(
              color: highlightValue
                  ? ChaerokColors.primaryDark
                  : ChaerokColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// 유적지 상세 시트 하단 버튼 (Figma F-02 / F-03).
///
/// - 방문 전: 「방문 인증하기」 + 길찾기
/// - 방문 후: 비활성 「이미 방문 인증한 장소예요」 + 필름 카메라 열기(필름이 남았을
///   때) + 길찾기
/// - 필름롤과 무관한 장소([visit] 없음): 길찾기만
///
/// 방문 전에는 카메라를 여는 길이 방문 인증뿐이라, 같은 동작의 버튼을 두 개
/// 두지 않도록 카메라 버튼을 숨긴다.
class HeritageSheetActions extends StatelessWidget {
  const HeritageSheetActions({
    super.key,
    required this.onDirections,
    this.visit,
  });

  final VoidCallback onDirections;
  final HeritageVisitInfo? visit;

  @override
  Widget build(BuildContext context) {
    final visit = this.visit;
    final onOpenCamera = visit != null && visit.isVisited
        ? visit.onOpenCamera
        : null;
    return Column(
      children: [
        if (visit != null) ...[
          ChaerokButton(
            text: visit.isVisited ? '이미 방문 인증한 장소예요' : '방문 인증하기',
            isEnabled: !visit.isVisited && visit.onVerifyVisit != null,
            onPressed: visit.onVerifyVisit,
          ),
          const SizedBox(height: ChaerokSpacing.xs),
        ],
        Row(
          children: [
            if (onOpenCamera != null) ...[
              Expanded(
                child: _OutlinedAction(
                  icon: Icons.photo_camera,
                  label: '필름 카메라 열기',
                  onPressed: onOpenCamera,
                ),
              ),
              const SizedBox(width: ChaerokSpacing.xs),
            ],
            Expanded(
              child: _OutlinedAction(
                icon: Icons.near_me,
                label: '길찾기',
                onPressed: onDirections,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _OutlinedAction extends StatelessWidget {
  const _OutlinedAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: ChaerokColors.primaryDark,
        minimumSize: const Size(0, 48),
        side: const BorderSide(color: ChaerokColors.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ChaerokSpacing.lg),
        ),
      ),
      icon: Icon(icon, size: 18),
      label: Text(
        label,
        style: ChaerokTypography.bodyMedium.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
