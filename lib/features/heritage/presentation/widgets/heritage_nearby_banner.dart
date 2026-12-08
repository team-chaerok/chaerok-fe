import 'package:chaerok/core/design_system/chaerok_colors.dart';
import 'package:chaerok/core/design_system/chaerok_radius.dart';
import 'package:chaerok/core/design_system/chaerok_spacing.dart';
import 'package:chaerok/core/design_system/chaerok_typography.dart';
import 'package:flutter/material.dart';

/// 유적지 반경 진입 배너 (Figma F-01a `HeritageNearbyBanner`).
///
/// 본문을 누르면 역사 이야기(장소 상세)로, X를 누르면 이번 필름롤에서 이
/// 장소 배너를 다시 띄우지 않는다. 방문 인증과는 별개로 듣기·읽기 진입만 한다.
class HeritageNearbyBanner extends StatelessWidget {
  const HeritageNearbyBanner({
    super.key,
    required this.placeName,
    required this.onTap,
    required this.onDismiss,
  });

  final String placeName;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(ChaerokRadius.lg);
    return Material(
      color: ChaerokColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: ChaerokColors.border),
      ),
      elevation: 0,
      shadowColor: Colors.transparent,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: ChaerokColors.primaryDark.withValues(alpha: 0.12),
              blurRadius: 18,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: onTap,
                borderRadius: radius,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    ChaerokSpacing.sm,
                    ChaerokSpacing.sm,
                    0,
                    ChaerokSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: ChaerokColors.sageLight,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.account_balance,
                          size: 20,
                          color: ChaerokColors.primaryDark,
                        ),
                      ),
                      const SizedBox(width: ChaerokSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '가까운 유적지에 왔어요',
                              style: ChaerokTypography.caption.copyWith(
                                color: ChaerokColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$placeName · 역사 이야기 보기',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ChaerokTypography.bodyMedium.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        size: 20,
                        color: ChaerokColors.textPrimary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: '닫기',
              onPressed: onDismiss,
              icon: const Icon(
                Icons.close,
                size: 18,
                color: ChaerokColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 유적지 방문 인증 직후 스낵바 (Figma F-01b).
/// 「역사 이야기 보기」를 누르면 [onOpenStory]로 장소 상세를 연다.
void showHeritageVisitedSnackBar(
  BuildContext context, {
  required String placeName,
  required VoidCallback onOpenStory,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('$placeName 방문을 기록했어요'),
        action: SnackBarAction(label: '역사 이야기 보기', onPressed: onOpenStory),
      ),
    );
}
