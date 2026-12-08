import 'package:chaerok/core/design_system/chaerok_colors.dart';
import 'package:chaerok/core/design_system/chaerok_radius.dart';
import 'package:chaerok/core/design_system/chaerok_shadows.dart';
import 'package:chaerok/core/design_system/chaerok_spacing.dart';
import 'package:chaerok/core/design_system/chaerok_typography.dart';
import 'package:chaerok/data/models/course_place_response.dart';
import 'package:chaerok/data/models/course_response.dart';
import 'package:flutter/material.dart';

/// 추천 코스 후보를 가로로 넘겨 보는 카드 캐러셀(Figma C-03′).
///
/// 지도 위에 떠 있는 작은 카드로, 장소를 「① → ② → ③」 흐름으로 보여 준다.
/// 카드를 넘기면 [onPageChanged]로 인덱스가 전달되고, 장소 칩을 탭하면
/// [onPlaceTap]으로 그 코스 안의 순번(1부터)이 전달된다. 카드는 코스를 훑어보는
/// 용도일 뿐 확정하지 않는다 — 확정은 호출부의 별도 버튼이 맡는다.
class RecommendedCourseCarousel extends StatefulWidget {
  const RecommendedCourseCarousel({
    super.key,
    required this.courses,
    required this.selectedIndex,
    required this.onPageChanged,
    required this.onPlaceTap,
    this.focusedPlaceOrder,
  });

  final List<CourseResponse> courses;
  final int selectedIndex;

  /// 선택된 코스에서 지도가 강조 중인 장소 순번(1부터). 없으면 null.
  final int? focusedPlaceOrder;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onPlaceTap;

  /// 카드 높이. 장소 칩이 두 줄까지 들어가는 높이다.
  static const double height = 152;

  @override
  State<RecommendedCourseCarousel> createState() =>
      _RecommendedCourseCarouselState();
}

class _RecommendedCourseCarouselState extends State<RecommendedCourseCarousel> {
  late final PageController _controller = PageController(
    initialPage: widget.selectedIndex,
    viewportFraction: 0.88,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      // 카드 그림자가 잘리지 않도록 위아래 여유를 둔다.
      height: RecommendedCourseCarousel.height + ChaerokSpacing.md,
      child: PageView.builder(
        controller: _controller,
        itemCount: widget.courses.length,
        onPageChanged: widget.onPageChanged,
        itemBuilder: (context, index) {
          final isSelected = index == widget.selectedIndex;
          return Padding(
            padding: const EdgeInsets.fromLTRB(
              ChaerokSpacing.xxs,
              ChaerokSpacing.xxs,
              ChaerokSpacing.xxs,
              ChaerokSpacing.sm,
            ),
            child: _CourseCard(
              course: widget.courses[index],
              position: index + 1,
              total: widget.courses.length,
              isSelected: isSelected,
              focusedPlaceOrder: isSelected ? widget.focusedPlaceOrder : null,
              onPlaceTap: widget.onPlaceTap,
            ),
          );
        },
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.course,
    required this.position,
    required this.total,
    required this.isSelected,
    required this.focusedPlaceOrder,
    required this.onPlaceTap,
  });

  final CourseResponse course;
  final int position;
  final int total;
  final bool isSelected;
  final int? focusedPlaceOrder;
  final ValueChanged<int> onPlaceTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        ChaerokSpacing.md,
        14,
        ChaerokSpacing.md,
        ChaerokSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: ChaerokColors.surface,
        borderRadius: BorderRadius.circular(ChaerokRadius.lg),
        border: Border.all(
          color: isSelected ? ChaerokColors.primaryDark : ChaerokColors.border,
          width: isSelected ? 1.5 : 1,
        ),
        boxShadow: ChaerokShadows.floating,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      course.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ChaerokTypography.bodyMedium.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '장소 ${course.places.length}곳',
                      style: ChaerokTypography.caption.copyWith(
                        color: ChaerokColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: ChaerokSpacing.xs),
              Text(
                '$position / $total',
                style: ChaerokTypography.caption.copyWith(
                  color: ChaerokColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: ChaerokSpacing.xs),
          // 장소가 많거나 이름이 길어도 카드 밖으로 넘치지 않게 자르고, 넘친
          // 칩은 세로로 스크롤해 볼 수 있게 한다(좁은 화면·글자 확대 대비).
          Expanded(
            child: ClipRect(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Wrap(
                  spacing: ChaerokSpacing.xxs,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final (index, place) in course.places.indexed) ...[
                      if (index > 0)
                        const Icon(
                          Icons.chevron_right,
                          size: 16,
                          color: ChaerokColors.textSecondary,
                        ),
                      _PlaceChip(
                        order: index + 1,
                        place: place,
                        isFocused: focusedPlaceOrder == index + 1,
                        onTap: () => onPlaceTap(index + 1),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 코스 안의 장소 하나. 유적지는 이름 옆에 역사 아이콘을 붙인다(카드가 좁아
/// 배지 대신 아이콘을 쓴다).
class _PlaceChip extends StatelessWidget {
  const _PlaceChip({
    required this.order,
    required this.place,
    required this.isFocused,
    required this.onTap,
  });

  final int order;
  final CoursePlaceResponse place;
  final bool isFocused;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isFocused ? ChaerokColors.sageLight : ChaerokColors.background,
      shape: const StadiumBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            ChaerokSpacing.xxs,
            ChaerokSpacing.xxs,
            10,
            ChaerokSpacing.xxs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: ChaerokColors.primaryDark,
                ),
                child: Text(
                  '$order',
                  style: ChaerokTypography.caption.copyWith(
                    fontSize: 11,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: Text(
                  place.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ChaerokTypography.caption.copyWith(
                    color: ChaerokColors.textPrimary,
                    fontWeight: isFocused ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ),
              if (place.isHeritageModeEligible) ...[
                const SizedBox(width: ChaerokSpacing.xxs),
                const Icon(
                  Icons.account_balance,
                  size: 14,
                  color: ChaerokColors.primaryDark,
                  semanticLabel: '역사·유적',
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
