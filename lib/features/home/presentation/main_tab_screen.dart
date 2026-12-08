import 'dart:async';
import 'dart:developer';

import 'package:chaerok/core/design_system/chaerok_colors.dart';
import 'package:chaerok/core/design_system/chaerok_radius.dart';
import 'package:chaerok/core/design_system/chaerok_spacing.dart';
import 'package:chaerok/core/design_system/chaerok_typography.dart';
import 'package:chaerok/features/explore/presentation/explore_screen.dart';
import 'package:chaerok/features/film_roll/domain/entity/film_roll.dart';
import 'package:chaerok/features/film_roll/domain/entity/film_roll_place.dart';
import 'package:chaerok/features/film_roll/domain/entity/film_roll_status.dart';
import 'package:chaerok/features/film_roll/film_roll_module.dart';
import 'package:chaerok/features/film_roll/presentation/page/visit_capture_screen.dart';
import 'package:chaerok/features/film_roll/presentation/widgets/film_roll_entry_flow.dart';
import 'package:chaerok/features/heritage/presentation/audio/heritage_mini_player.dart';
import 'package:chaerok/features/home/presentation/home_dashboard_screen.dart';
import 'package:chaerok/features/home/presentation/widgets/home_bottom_navigation.dart';
import 'package:flutter/material.dart';

/// 로그인 이후 진입하는 5탭(홈/채록길/카메라/필름/마이) 하단 네비게이션 셸.
/// 카메라는 탭 전환이 아니라 즉시 액션이므로 [HomeBottomNavigation]의
/// `onCameraTap` 콜백으로 별도 처리하고, IndexedStack은 나머지 4탭만 갖는다.
class MainTabScreen extends StatefulWidget {
  const MainTabScreen({super.key});

  @override
  State<MainTabScreen> createState() => _MainTabScreenState();
}

class _MainTabScreenState extends State<MainTabScreen> {
  static const _tag = 'MainTabScreen';

  /// 홈 탭 인덱스. 다른 탭에서 홈으로 복귀하거나 카메라 액션이 끝나면
  /// 진행중 필름롤·근처 장소가 바뀌었을 수 있으므로 홈 대시보드를 새로고침한다.
  static const _homeTabIndex = 0;

  /// 채록길 탭 인덱스. 이 탭으로 이동하거나 카메라 액션이 끝나면
  /// 진행중 필름롤 상태가 바뀌었을 수 있으므로 모드를 재평가한다.
  static const _exploreTabIndex = 1;

  final GlobalKey<HomeDashboardScreenState> _homeKey =
      GlobalKey<HomeDashboardScreenState>();
  final GlobalKey<ExploreScreenState> _exploreKey =
      GlobalKey<ExploreScreenState>();

  int _selectedIndex = 0;
  bool _isResolvingCameraEntry = false;

  void _onTabSelected(int index) {
    setState(() => _selectedIndex = index);
    if (index == _homeTabIndex) {
      unawaited(_homeKey.currentState?.refresh() ?? Future.value());
    } else if (index == _exploreTabIndex) {
      unawaited(_exploreKey.currentState?.reevaluate() ?? Future.value());
    }
  }

  void _onExploreRequested() {
    setState(() => _selectedIndex = _exploreTabIndex);
    unawaited(_exploreKey.currentState?.reevaluate() ?? Future.value());
  }

  /// 카메라 액션: 진행중 필름롤이 있으면 다음 미방문 장소 촬영으로 바로 진입하고,
  /// 없으면 "지역 선택하기"/"자유 촬영하기" 선택지를 보여준다.
  Future<void> _onCameraTap() async {
    if (_isResolvingCameraEntry) return;
    setState(() => _isResolvingCameraEntry = true);

    try {
      final recovered = await FilmRollModule.instance
          .recoverLastActiveFilmRoll();
      if (!mounted) return;

      if (recovered == null) {
        await _showNoActiveFilmRollSheet();
        return;
      }

      if (recovered.status == FilmRollStatus.developing) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('현상 중인 필름롤이에요. 완료되면 알려드릴게요.')),
        );
        return;
      }

      final places = await FilmRollModule.instance.filmRollPlaceRepository
          .findByFilmRoll(recovered.id);
      if (!mounted) return;

      FilmRollPlace? nextPlace;
      for (final place in places) {
        if (!place.isVisited) {
          nextPlace = place;
          break;
        }
      }

      // 미방문 장소가 남아있으면 그 장소의 방문 인증 촬영으로 진입한다.
      // 3곳을 모두 인증했다면(nextPlace == null) 그것으로 끝이 아니라, 필름이
      // 남아있는 한(총 24장) "자유 촬영"으로 계속 찍을 수 있어야 한다 —
      // 이 경우 가장 최근에 인증한 장소에 사진을 귀속시킨다.
      final targetPlace = nextPlace ?? _mostRecentlyVisitedPlace(places);
      if (targetPlace == null) {
        // 코스 미선택 등으로 촬영할 장소 자체가 없는 경우. 조용히 탭만 옮기면
        // (이미 채록길 탭이면 화면 변화가 없어) 버튼이 반응하지 않는 것처럼
        // 보이므로, 이유를 알리고 코스 선택으로 바로 이어준다.
        await _showNeedsCourseSelectionDialog(recovered);
        return;
      }

      final isFreeCapture = nextPlace == null;
      if (isFreeCapture) {
        final photoCount = await FilmRollModule.instance.getFilmRollPhotoCount(
          recovered.id,
        );
        if (!mounted) return;
        if (photoCount >= FilmRoll.maxExposureCount) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('필름을 다 썼어요. 지역을 벗어나 현상해보세요.')),
          );
          return;
        }
      }

      final captured = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => VisitCaptureScreen(
            filmRollId: recovered.id,
            filmRollPlaceId: targetPlace.id,
          ),
        ),
      );
      // 자유 촬영은 이미 인증된 장소를 재사용하는 것일 뿐이므로 방문 인증을
      // 다시 처리하지 않는다(방문 인증은 장소당 최초 1장에만 해당).
      if (captured == true && !isFreeCapture) {
        try {
          await FilmRollModule.instance.completeVisit(targetPlace.id);
        } catch (e, st) {
          log('방문 완료 처리 실패', name: _tag, error: e, stackTrace: st);
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('촬영은 완료됐지만 방문 처리에 실패했어요.')),
          );
        }
      }
      if (captured == true) {
        // completeVisit()과 자유 촬영의 savePhoto 모두 로컬 DB만 갱신한다.
        // FilmRollController를 거치지 않는 이 진입점에서는 아무도 서버
        // 동기화를 트리거하지 않으므로, 여기서 직접 걸어주지 않으면 이
        // 방문/사진은 서버에 영원히 반영되지 않는다(로컬/서버 상태 불일치의
        // 원인). 방문 인증이든 자유 촬영이든 항상 시도한다.
        unawaited(
          FilmRollModule.instance.filmRollSyncService.syncFilmRoll(
            recovered.id,
          ),
        );
      }
    } catch (e, st) {
      log('카메라 진입 실패', name: _tag, error: e, stackTrace: st);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('카메라를 여는 중 문제가 발생했어요.')));
    } finally {
      if (mounted) setState(() => _isResolvingCameraEntry = false);
      unawaited(_exploreKey.currentState?.reevaluate() ?? Future.value());
      unawaited(_homeKey.currentState?.refresh() ?? Future.value());
    }
  }

  /// 코스를 고르기 전에는 촬영할 장소가 없어 카메라를 열 수 없음을 알리고,
  /// "코스 선택하기"로 코스 선택 화면을 바로 연다. 필름롤에 지역 정보가 없으면
  /// 코스 선택 버튼이 있는 채록길 탭으로 이동한다.
  Future<void> _showNeedsCourseSelectionDialog(FilmRoll filmRoll) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('코스를 먼저 선택해 주세요'),
        content: const Text(
          '촬영할 장소가 정해져야 사진을 찍을 수 있어요.\n'
          '추천 코스를 고르거나 직접 코스를 만들어 보세요.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('코스 선택하기'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final regionId = filmRoll.regionId;
    if (regionId == null) {
      _onExploreRequested();
      return;
    }
    await pushCourseSelectionAndConfirm(
      context,
      filmRollId: filmRoll.id,
      regionId: regionId,
    );
  }

  /// 자유 촬영 사진을 귀속시킬 대상. 방문 인증된 장소 중 가장 최근에
  /// 인증된 곳을 고른다(없으면 null, [visitedAt]이 없는 방문 기록은 없음).
  FilmRollPlace? _mostRecentlyVisitedPlace(List<FilmRollPlace> places) {
    final visited = places.where((place) => place.isVisited).toList()
      ..sort(
        (a, b) =>
            (a.visitedAt ?? DateTime(0)).compareTo(b.visitedAt ?? DateTime(0)),
      );
    return visited.isEmpty ? null : visited.last;
  }

  Future<void> _showNoActiveFilmRollSheet() {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: ChaerokColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ChaerokRadius.lg),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: ChaerokSpacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: ChaerokSpacing.lg,
                    vertical: ChaerokSpacing.xs,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '진행중인 필름롤이 없어요',
                      style: ChaerokTypography.bodyMedium,
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.explore_outlined),
                  title: const Text('지역 선택하기'),
                  subtitle: const Text('채록길에서 지역을 고르고 필름롤을 시작해요'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _onExploreRequested();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          HomeDashboardScreen(
            key: _homeKey,
            onExploreRegionRequested: (region) {
              _onExploreRequested();
              _exploreKey.currentState?.selectRegion(region);
            },
          ),
          ExploreScreen(key: _exploreKey),
        ],
      ),
      // 역사 이야기 오디오를 듣는 중이면 하단 탭 바로 위에 미니 플레이어를
      // 띄운다(F-06). 카메라는 이 화면 위로 열리므로 자연히 가려진다.
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          HeritageMiniPlayer(),
          HomeBottomNavigation(
            selectedIndex: _selectedIndex,
            onItemSelected: _onTabSelected,
            onCameraTap: _onCameraTap,
          ),
        ],
      ),
    );
  }
}
