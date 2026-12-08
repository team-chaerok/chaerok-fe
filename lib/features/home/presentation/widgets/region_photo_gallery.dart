import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:chaerok/core/design_system/chaerok_colors.dart';
import 'package:chaerok/core/design_system/chaerok_radius.dart';
import 'package:chaerok/core/design_system/chaerok_spacing.dart';
import 'package:chaerok/core/design_system/chaerok_typography.dart';
import 'package:chaerok/data/models/place_category.dart';
import 'package:chaerok/features/film_roll/domain/entity/film_roll.dart';
import 'package:chaerok/features/film_roll/domain/entity/film_roll_photo.dart';
import 'package:chaerok/features/film_roll/domain/entity/film_roll_place.dart';
import 'package:chaerok/features/film_roll/domain/visit_category_progress.dart';
import 'package:chaerok/features/film_roll/domain/visit_verification.dart';
import 'package:chaerok/features/film_roll/film_roll_module.dart';
import 'package:chaerok/features/film_roll/presentation/page/visit_capture_screen.dart';
import 'package:chaerok/features/film_roll/presentation/widgets/guidance_card.dart';
import 'package:chaerok/features/film_roll/presentation/widgets/visit_gate_message.dart';
import 'package:chaerok/features/heritage/data/heritage_banner_dismiss_store.dart';
import 'package:chaerok/features/heritage/domain/nearby_heritage_place.dart';
import 'package:chaerok/features/heritage/presentation/widgets/heritage_nearby_banner.dart';
import 'package:chaerok/features/heritage/presentation/widgets/heritage_visit_section.dart';
import 'package:chaerok/features/home/presentation/models/home_card_data.dart';
import 'package:chaerok/features/home/presentation/widgets/place_detail_sheet.dart';
import 'package:chaerok/features/home/presentation/widgets/place_image.dart';
import 'package:chaerok/features/location/data/location_permission_service.dart';
import 'package:chaerok/shared/widgets/chaerok_button.dart';
import 'package:chaerok/shared/widgets/chaerok_film_strip_frame.dart';
import 'package:chaerok/shared/widgets/chaerok_heritage_badge.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

const _tag = 'RegionPhotoGallery';

/// 카테고리 칩 표시 순서. 관광/식당/카페·디저트 3그룹만 다룬다([unknown] 제외).
const List<PlaceCategoryGroup> _categoryChips = [
  PlaceCategoryGroup.tourism,
  PlaceCategoryGroup.food,
  PlaceCategoryGroup.cafeDessert,
];

const Map<PlaceCategoryGroup, String> _categoryLabels = {
  PlaceCategoryGroup.tourism: '관광지',
  PlaceCategoryGroup.food: '식당',
  PlaceCategoryGroup.cafeDessert: '카페',
};

/// "현재여행지역" 카드의 필름롤 사진 갤러리. 필름스트립은 관광지→식당→카페
/// 순으로 코스에 담긴 장소를 한 칸씩 보여준다 — 인증(촬영) 완료한 장소는 그
/// 사진을, 아직 안 간 장소는 빈 칸을 보여주고 탭하면 그 장소를 인증하는
/// 카메라 화면으로 이어진다. 위쪽 큰 사진은 그중 고른(또는 기본값인 관광지의
/// 가장 최근) 사진을 보여준다. 카테고리 태그는 버튼이 아니라 각 칸 중앙 위에
/// 개별로 뜨며, 그 칸이 지금 큰 사진으로 보여주는 사진이면 초록색으로 켜진다.
class RegionPhotoGallery extends StatefulWidget {
  const RegionPhotoGallery({
    super.key,
    required this.filmRollId,
    required this.photos,
    required this.places,
    required this.onVisitCompleted,
    this.currentPosition,
    @visibleForTesting this.debugFetchCurrentPosition,
  });

  /// 인증 카메라([VisitCaptureScreen])를 열 때 필요한 이 필름롤의 id.
  final String filmRollId;

  /// 이 필름롤에서 촬영된 전체 사진(최대 [FilmRoll.maxExposureCount]장).
  final List<FilmRollPhoto> photos;

  /// 코스에 담긴 장소 목록. 필름스트립 칸 하나하나가 이 장소 하나하나와 대응한다.
  final List<FilmRollPlace> places;

  /// 미방문 장소를 카메라로 인증하고 돌아오면 호출한다 — 부모가 최신 방문/
  /// 사진 상태를 다시 읽어와야 이 위젯도 갱신된 [photos]/[places]를 받는다.
  final Future<void> Function() onVisitCompleted;

  /// 홈 화면이 마지막으로 확인한 위치(예: 위치 인증 시점 좌표) — 안내 카드가
  /// 탭 전에 보여줄 상태 문구를 여기서 평가한다. null이면 탭 전까지 항상
  /// "현재 위치를 확인하는 중이에요"로 보인다. 실제 인증 가부(탭 시 동작)는
  /// 항상 탭 시점에 새로 조회한 좌표를 기준으로 판단하므로 이 값이 낡아도
  /// 안전하다.
  final Position? currentPosition;

  /// 테스트에서 실제 위치 서비스 대신 결과를 주입하기 위한 훅
  /// (`HomeDashboardScreen.debugRunLocationVerification`과 동일한 패턴).
  @visibleForTesting
  final Future<Position?> Function()? debugFetchCurrentPosition;

  @override
  State<RegionPhotoGallery> createState() => _RegionPhotoGalleryState();
}

class _RegionPhotoGalleryState extends State<RegionPhotoGallery> {
  /// 아직 사진을 하나도 고르지 않았을 때 큰 사진·태그가 기본으로 가리키는
  /// 카테고리.
  static const _defaultCategory = PlaceCategoryGroup.tourism;

  /// 큰 사진이 지금 가리키는 [_placesByCategoryOrder] 안의 인덱스. 필름스트립
  /// 탭·큰 사진 좌우 스와이프 둘 다 이 값을 갱신하는 단일 소스다.
  late int _heroIndex;
  late final PageController _heroController;

  /// 탭 시점에 새로 조회한 좌표. 안내 카드는 이 값이 있으면 [widget.currentPosition]
  /// 대신 이 값으로 상태 문구를 다시 평가한다.
  Position? _refreshedPosition;
  bool _isVerifyingLocation = false;
  bool _isOpeningFreeCapture = false;

  Position? get _effectivePosition =>
      _refreshedPosition ?? widget.currentPosition;

  static const _heritageDismissStore = HeritageBannerDismissStore();

  /// 이번 필름롤에서 반경 진입 배너를 닫은 장소 id. 불러오기 전에는 null이며,
  /// 이때는 이미 닫은 배너가 잠깐 보였다 사라지지 않도록 배너를 띄우지 않는다.
  Set<String>? _dismissedHeritageIds;

  @override
  void initState() {
    super.initState();
    _heroIndex = _initialHeroIndex();
    _heroController = PageController(initialPage: _heroIndex);
    unawaited(_loadDismissedHeritageIds());
    // 다른 화면에서 배너를 닫으면 이 화면도 다시 읽는다.
    HeritageBannerDismissStore.changes.addListener(_onHeritageDismissChanged);
  }

  Future<void> _loadDismissedHeritageIds() async {
    // 저장소를 읽지 못해도 화면은 그대로 두고 배너만 기본값(닫은 장소 없음)으로 띄운다.
    try {
      final ids = await _heritageDismissStore.dismissedPlaceIds(
        widget.filmRollId,
      );
      if (!mounted) return;
      setState(() => _dismissedHeritageIds = ids);
    } catch (e, st) {
      log('유적지 배너 닫기 기록 조회 실패', name: _tag, error: e, stackTrace: st);
      if (mounted) setState(() => _dismissedHeritageIds = const {});
    }
  }

  /// 반경 진입 배너에 띄울 유적지(F-01a). 위치는 앱에서만 판단한다.
  FilmRollPlace? get _nearbyHeritagePlace {
    final dismissed = _dismissedHeritageIds;
    if (dismissed == null) return null;
    final position = _effectivePosition;
    return findNearbyHeritagePlace(
      latitude: position?.latitude,
      longitude: position?.longitude,
      places: widget.places,
      dismissedPlaceIds: dismissed,
    );
  }

  void _onHeritageDismissChanged() => unawaited(_loadDismissedHeritageIds());

  void _dismissHeritageBanner(FilmRollPlace place) {
    setState(
      () => _dismissedHeritageIds = {...?_dismissedHeritageIds, place.id},
    );
    unawaited(_heritageDismissStore.dismiss(widget.filmRollId, place.id));
  }

  /// 유적지 방문 인증 직후 「역사 이야기 보기」 스낵바(F-01b). 시트는 방문
  /// 처리 이후의 최신 장소 상태로 연다.
  void _showHeritageVisitedSnackBar(FilmRollPlace place) {
    if (!place.isHeritageModeEligible || !mounted) return;
    showHeritageVisitedSnackBar(
      context,
      placeName: place.name,
      onOpenStory: () {
        if (!mounted) return;
        final latest = widget.places.firstWhere(
          (p) => p.id == place.id,
          orElse: () => place,
        );
        unawaited(_showPlaceDetailSheet(latest));
      },
    );
  }

  @override
  void dispose() {
    HeritageBannerDismissStore.changes.removeListener(
      _onHeritageDismissChanged,
    );
    _heroController.dispose();
    super.dispose();
  }

  /// 코스에 담긴 장소가 없으면 0(빈 상태), 있으면 기본 카테고리(관광지)에서
  /// 아직 안 간 장소를 우선하고(방문 순서대로) 없으면 그 카테고리의 첫 장소를
  /// 가리키는 인덱스.
  int _initialHeroIndex() {
    final orderedPlaces = _placesByCategoryOrder;
    if (orderedPlaces.isEmpty) return 0;
    final defaultPlace = _placeFor(_defaultCategory);
    if (defaultPlace == null) return 0;
    final index = orderedPlaces.indexWhere((p) => p.id == defaultPlace.id);
    return index < 0 ? 0 : index;
  }

  /// 필름스트립에 보여줄 코스 장소 전체 — 관광지→식당→카페 순으로 묶고,
  /// 묶음 안에서는 코스 방문 순서(visitOrder)대로 정렬한다. 칸 하나하나가
  /// 사진이 아니라 장소 하나하나에 대응한다.
  List<FilmRollPlace> get _placesByCategoryOrder {
    final byCategory = <PlaceCategoryGroup, List<FilmRollPlace>>{};
    for (final place in widget.places) {
      final category = resolvePlaceCategoryGroup(place.category);
      (byCategory[category] ??= []).add(place);
    }
    final result = <FilmRollPlace>[];
    for (final category in _categoryChips) {
      final matches = (byCategory[category] ?? const <FilmRollPlace>[]).toList()
        ..sort((a, b) => a.visitOrder.compareTo(b.visitOrder));
      result.addAll(matches);
    }
    return result;
  }

  /// 장소 하나의 대표 사진(여러 장 찍었다면 가장 최근 것). 아직 안 찍었으면 null.
  FilmRollPhoto? _photoForPlace(FilmRollPlace place) {
    return _mostRecentOf(
      widget.photos
          .where((photo) => photo.filmRollPlaceId == place.id)
          .toList(),
    );
  }

  FilmRollPhoto? _mostRecentOf(List<FilmRollPhoto> photos) {
    if (photos.isEmpty) return null;
    return photos.reduce((a, b) => a.takenAt.isAfter(b.takenAt) ? a : b);
  }

  /// 아직 사진이 없을 때 큰 사진 자리에 보여줄, 이미 코스에 넣어둔 장소.
  /// 아직 안 가본 장소를 우선하고(방문 순서대로), 카테고리에 담긴 장소가
  /// 없으면 null(그때는 빈 placeholder로 폴백).
  FilmRollPlace? _placeFor(PlaceCategoryGroup category) {
    final matches =
        widget.places
            .where(
              (place) => resolvePlaceCategoryGroup(place.category) == category,
            )
            .toList()
          ..sort((a, b) => a.visitOrder.compareTo(b.visitOrder));
    if (matches.isEmpty) return null;
    return matches.firstWhere(
      (place) => !place.isVisited,
      orElse: () => matches.first,
    );
  }

  /// 큰 사진을 [place]가 있는 페이지로 이동시킨다(필름스트립 태그·이미 인증된
  /// 사진 타일 탭이 공유하는 동작). 코스에 없는 장소면 아무것도 하지 않는다.
  void _jumpHeroTo(FilmRollPlace place) {
    final index = _placesByCategoryOrder.indexWhere((p) => p.id == place.id);
    if (index < 0) return;
    setState(() => _heroIndex = index);
    if (_heroController.hasClients) {
      _heroController.jumpToPage(index);
    }
  }

  /// 필름스트립 칸을 탭했을 때: 이미 인증(촬영)한 장소면 그 사진을 큰 사진
  /// 자리로 선택하고, 아직 안 간 장소면 [_onVerifyTap]으로 방문 인증을
  /// 시도한다("다음 장소" 카드의 CTA와 동일한 게이트를 거친다).
  Future<void> _onPlaceTileTap(
    FilmRollPlace place,
    FilmRollPhoto? photo,
  ) async {
    if (photo != null) {
      _jumpHeroTo(place);
      return;
    }
    await _onVerifyTap(place);
  }

  Future<Position?> _fetchCurrentPosition() {
    final override = widget.debugFetchCurrentPosition;
    return override != null
        ? override()
        : LocationPermissionService.getCurrentPosition();
  }

  /// 방문 순서상 아직 인증하지 않은 첫 장소. 없으면(모두 인증) null.
  FilmRollPlace? get _nextPlace {
    final ordered = [...widget.places]
      ..sort((a, b) => a.visitOrder.compareTo(b.visitOrder));
    for (final place in ordered) {
      if (!place.isVisited) return place;
    }
    return null;
  }

  /// 자유 촬영 사진을 귀속시킬 대상 — 인증된 장소 중 가장 최근에 인증된 곳.
  FilmRollPlace? get _mostRecentlyVisitedPlace {
    final visited = widget.places.where((place) => place.isVisited).toList()
      ..sort(
        (a, b) =>
            (a.visitedAt ?? DateTime(0)).compareTo(b.visitedAt ?? DateTime(0)),
      );
    return visited.isEmpty ? null : visited.last;
  }

  /// "다음 장소" 카드의 CTA와 필름스트립 미방문 칸 탭이 공유하는 인증 시도
  /// 핸들러. 탭 시점에 새로 좌표를 조회해 게이트를 평가하고, 통과 못하면
  /// 카메라를 열지 않고 안내 문구만 스낵바로 보여준다.
  Future<void> _onVerifyTap(FilmRollPlace place) async {
    if (_isVerifyingLocation) return;

    setState(() => _isVerifyingLocation = true);
    final Position? position;
    try {
      position = await _fetchCurrentPosition();
    } finally {
      if (mounted) setState(() => _isVerifyingLocation = false);
    }
    if (!mounted) return;
    if (position != null) setState(() => _refreshedPosition = position);

    final gate = evaluateVisitGate(
      position: position,
      placeLatitude: place.latitude,
      placeLongitude: place.longitude,
      alreadyVisited: place.isVisited,
    );
    if (!gate.canVerify) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(gate.message)));
      return;
    }

    final captured = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => VisitCaptureScreen(
          filmRollId: widget.filmRollId,
          filmRollPlaceId: place.id,
        ),
      ),
    );
    if (captured != true || !mounted) return;

    var saved = false;
    try {
      await FilmRollModule.instance.completeVisit(place.id);
      saved = true;
    } catch (e, st) {
      log('방문 완료 처리 실패', name: _tag, error: e, stackTrace: st);
    }
    // completeVisit() 성공 여부와 무관하게 항상 동기화를 시도한다 — 사진
    // 자체는 촬영 시점에 이미 로컬에 저장돼 있으므로, completeVisit이
    // 실패해도 사진 push는 그대로 진행돼야 한다. completeVisit()은 로컬
    // DB만 갱신하고 FilmRollController를 거치지 않는 이 진입점에서는
    // 아무도 서버 동기화를 트리거하지 않으므로, 여기서 직접 걸어주지 않으면
    // 서버에 영원히 반영되지 않는다(로컬/서버 상태 불일치의 원인).
    unawaited(
      FilmRollModule.instance.filmRollSyncService.syncFilmRoll(
        widget.filmRollId,
      ),
    );
    await widget.onVisitCompleted();
    if (!mounted) return;
    if (saved) {
      _showHeritageVisitedSnackBar(place);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('방문 기록을 저장하지 못했어요. 다시 시도해 주세요.')),
      );
    }
  }

  /// "자유 촬영" 카드의 CTA — 이미 인증된 장소이므로 게이트 없이 바로 카메라를
  /// 열고, 반환 후 동기화는 하되 [FilmRollModule.completeVisit]은 호출하지
  /// 않는다(중복 인증 방지). 첫 push가 끝나기 전에 버튼이 다시 눌려 카메라
  /// 화면이 중복으로 쌓이지 않도록 push가 끝날 때까지 잠근다.
  Future<void> _onFreeCaptureTap(FilmRollPlace place) async {
    if (_isOpeningFreeCapture) return;
    setState(() => _isOpeningFreeCapture = true);
    try {
      final captured = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => VisitCaptureScreen(
            filmRollId: widget.filmRollId,
            filmRollPlaceId: place.id,
          ),
        ),
      );
      if (captured != true || !mounted) return;

      unawaited(
        FilmRollModule.instance.filmRollSyncService.syncFilmRoll(
          widget.filmRollId,
        ),
      );
      await widget.onVisitCompleted();
    } finally {
      if (mounted) setState(() => _isOpeningFreeCapture = false);
    }
  }

  /// hero와 필름스트립 사이 안내 섹션. 미방문 장소가 있으면 "다음 장소"
  /// 카드를, 코스 필수 장소를 모두 인증했고 필름이 남았으면 "자유 촬영"
  /// 카드를 보여준다. 둘 다 아니면(장소 없음/필름 소진) null.
  Widget? _buildGuidanceSection() {
    final nextPlace = _nextPlace;
    if (nextPlace != null) {
      final gate = evaluateVisitGate(
        position: _effectivePosition,
        placeLatitude: nextPlace.latitude,
        placeLongitude: nextPlace.longitude,
        alreadyVisited: nextPlace.isVisited,
      );
      return GuidanceCard(
        title: '다음 장소',
        titleTrailing: nextPlace.isHeritageModeEligible
            ? const ChaerokHeritageBadge()
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(nextPlace.name, style: ChaerokTypography.bodyLarge),
            const SizedBox(height: ChaerokSpacing.xxs),
            Text(
              nextPlace.address,
              style: ChaerokTypography.caption.copyWith(
                color: ChaerokColors.textSecondary,
              ),
            ),
            const SizedBox(height: ChaerokSpacing.xs),
            VisitGateMessage(gate: gate),
            const SizedBox(height: ChaerokSpacing.sm),
            ChaerokButton(
              text: '방문 인증하기',
              isLoading: _isVerifyingLocation,
              onPressed: () => _onVerifyTap(nextPlace),
            ),
          ],
        ),
      );
    }

    final freeCaptureTarget = _mostRecentlyVisitedPlace;
    final photoCount = widget.photos.length;
    if (freeCaptureTarget != null && photoCount < FilmRoll.maxExposureCount) {
      return GuidanceCard(
        title: '자유 촬영',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '모든 장소 인증을 마쳤어요. 필름이 남아있는 동안 자유롭게 더 찍어보세요.',
              style: ChaerokTypography.bodyMedium,
            ),
            const SizedBox(height: ChaerokSpacing.xs),
            Text(
              '$photoCount/${FilmRoll.maxExposureCount}장',
              style: ChaerokTypography.caption.copyWith(
                color: ChaerokColors.textSecondary,
              ),
            ),
            const SizedBox(height: ChaerokSpacing.sm),
            ChaerokButton(
              text: '필름 카메라 열기',
              isLoading: _isOpeningFreeCapture,
              onPressed: () => _onFreeCaptureTap(freeCaptureTarget),
            ),
          ],
        ),
      );
    }

    return null;
  }

  /// 큰 사진을 탭했을 때 그 칸이 가리키는 장소의 상세 정보를 바텀시트로
  /// 보여준다. 인증 여부와 무관하게 열리며, 촬영한 사진이 있으면 그 사진들을
  /// 함께 보여준다([PlaceDetailSheet] 참고).
  Future<void> _showPlaceDetailSheet(FilmRollPlace place) {
    final placePhotos = widget.photos
        .where((photo) => photo.filmRollPlaceId == place.id)
        .toList();
    final canCaptureMore = widget.photos.length < FilmRoll.maxExposureCount;
    return showPlaceDetailSheet(
      context,
      place: PlaceDetailSheetPlace.fromFilmRollPlace(place),
      photos: placePhotos,
      // 유적지 모드에서 시트 안 버튼으로 바로 방문 인증·촬영할 수 있게, 이
      // 화면이 가진 인증 게이트와 자유 촬영 흐름을 그대로 넘긴다.
      heritageVisit: HeritageVisitInfo(
        isVisited: place.isVisited,
        visitedAt: place.visitedAt,
        photoCount: placePhotos.length,
        onVerifyVisit: () => unawaited(_onVerifyTap(place)),
        onOpenCamera: canCaptureMore
            ? () => unawaited(_onFreeCaptureTap(place))
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final orderedPlaces = _placesByCategoryOrder;
    final safeIndex = orderedPlaces.isEmpty
        ? 0
        : _heroIndex.clamp(0, orderedPlaces.length - 1);
    final guidance = _buildGuidanceSection();

    // "다음 장소"/"자유 촬영" 카드가 더해지면(둘 다 없을 때보다) 전체 높이가
    // 카드 영역을 넘을 수 있어, 넘치는 대신 스크롤되도록 감싼다.
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              _buildHero(orderedPlaces, safeIndex),
              if (_nearbyHeritagePlace case final heritagePlace?)
                Positioned(
                  top: ChaerokSpacing.sm,
                  left: ChaerokSpacing.md,
                  right: ChaerokSpacing.md,
                  child: HeritageNearbyBanner(
                    placeName: heritagePlace.name,
                    onTap: () =>
                        unawaited(_showPlaceDetailSheet(heritagePlace)),
                    onDismiss: () => _dismissHeritageBanner(heritagePlace),
                  ),
                ),
            ],
          ),
          if (guidance != null)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ChaerokSpacing.md,
              ),
              child: guidance,
            ),
          const SizedBox(height: ChaerokSpacing.sm),
          _FilmStrip(
            places: orderedPlaces,
            photoForPlace: _photoForPlace,
            selectedIndex: safeIndex,
            onTap: _onPlaceTileTap,
            onTagTap: _jumpHeroTo,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ChaerokSpacing.md,
              vertical: ChaerokSpacing.xs,
            ),
            child: Row(
              children: [
                Text(
                  '${widget.photos.length} / ${FilmRoll.maxExposureCount}',
                  style: ChaerokTypography.bodyLarge,
                ),
                const SizedBox(width: ChaerokSpacing.xs),
                const Icon(
                  Icons.info_outline,
                  size: 14,
                  color: ChaerokColors.textSecondary,
                ),
                const SizedBox(width: ChaerokSpacing.xxs),
                Text(
                  '지역 내 최대 ${FilmRoll.maxExposureCount}장',
                  style: ChaerokTypography.caption.copyWith(
                    color: ChaerokColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 필름 느낌을 내는 위아래 검은 띠 두께.
  static const double _heroFilmEdgeHeight = 10;

  /// 사진 영역 세로 크기(검은 띠 제외, 순수 사진).
  static const double _heroPhotoHeight = 294;

  /// 큰 사진 — 코스 장소 순서(관광지→식당→카페, 각 묶음 안에서는 방문 순서)
  /// 그대로 좌우로 스와이프된다. 인증(촬영)한 장소는 그 사진을, 아직 안 간
  /// 장소는 "가 볼 장소" 미리보기를 보여준다.
  Widget _buildHero(List<FilmRollPlace> places, int index) {
    final pageCount = places.isEmpty ? 1 : places.length;
    final currentPlace = places.isEmpty ? null : places[index];
    final currentPhoto = currentPlace == null
        ? null
        : _photoForPlace(currentPlace);
    final previewPlace = currentPhoto == null ? currentPlace : null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const ColoredBox(
            color: Colors.black,
            child: SizedBox(
              width: double.infinity,
              height: _heroFilmEdgeHeight,
            ),
          ),
          SizedBox(
            height: _heroPhotoHeight,
            child: PageView.builder(
              controller: _heroController,
              itemCount: pageCount,
              onPageChanged: (i) => setState(() => _heroIndex = i),
              itemBuilder: (context, i) {
                if (places.isEmpty) {
                  return const ColoredBox(color: ChaerokColors.surface);
                }
                final place = places[i];
                return GestureDetector(
                  onTap: () => _showPlaceDetailSheet(place),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _heroSlide(context, _photoForPlace(place), place),
                      if (place.isHeritageModeEligible)
                        const Positioned(
                          top: ChaerokSpacing.sm,
                          left: ChaerokSpacing.md,
                          child: ChaerokHeritageBadge(),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          const ColoredBox(
            color: Colors.black,
            child: SizedBox(
              width: double.infinity,
              height: _heroFilmEdgeHeight,
            ),
          ),
          if (previewPlace != null) ...[
            const SizedBox(height: ChaerokSpacing.xs),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ChaerokSpacing.md,
              ),
              child: Text(
                '가 볼 장소 · ${previewPlace.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ChaerokTypography.bodyMedium.copyWith(
                  color: ChaerokColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _heroSlide(
    BuildContext context,
    FilmRollPhoto? photo,
    FilmRollPlace previewPlace,
  ) {
    if (photo != null) {
      // 카메라 원본 해상도를 그대로 디코딩하면, 스와이프로 지나간 페이지도
      // PageView가 keep-alive로 살려둔 채 여러 장이 한꺼번에 메모리에
      // 올라가 디코딩 실패(→ errorBuilder 회색 슬롯)로 이어질 수 있다.
      // 실제 표시 높이로 다운샘플링해 디코딩 메모리를 크게 줄인다.
      final cacheHeight =
          (_heroPhotoHeight * MediaQuery.of(context).devicePixelRatio).round();
      return Image.file(
        File(photo.originalPath),
        fit: BoxFit.cover,
        width: double.infinity,
        cacheHeight: cacheHeight,
        // 앱 재설치 등으로 원본 파일이 사라졌으면 회색 슬롯으로 폴백한다.
        errorBuilder: (context, error, stackTrace) =>
            const ColoredBox(color: ChaerokColors.surface),
      );
    }
    return PlaceImage(
      imageUrl: previewPlace.imageUrl,
      mood: moodForCategory(resolvePlaceCategoryGroup(previewPlace.category)),
    );
  }
}

/// 필름스트립 각 칸 위에 뜨는 카테고리 태그. 그 칸이 지금 큰 사진으로 보여주는
/// 사진(선택된 상태)이면 초록색으로 켜진다 — 사진 테두리 대신 이 태그 색이
/// 선택 표시를 대신한다.
class _CategoryTag extends StatelessWidget {
  const _CategoryTag({required this.label, required this.selected});

  final String label;
  final bool selected;

  static const double _height = 20;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _height,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: ChaerokSpacing.xs,
            vertical: 2,
          ),
          decoration: BoxDecoration(
            color: selected ? ChaerokColors.primary : ChaerokColors.surface,
            borderRadius: BorderRadius.circular(ChaerokRadius.sm),
          ),
          child: Text(
            label,
            style: ChaerokTypography.caption.copyWith(
              color: selected ? Colors.white : ChaerokColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// 필름스트립 — 칸 하나하나가 코스 장소 하나하나에 대응한다. 인증(촬영)
/// 완료한 장소는 그 사진을, 아직 안 간 장소는 빈 프레임을 보여준다. 검은
/// 필름 띠 위아래에 스프라켓 구멍을 두르는 틀은 내용과 무관하게 항상
/// 유지한다(Figma node 37:1828 "빈 필름" 모양을 그대로 따른다). 카테고리
/// 태그는 이 검은 틀 밖, 각 칸 중앙 바로 위에 별도 줄로 떠 있고(선택된 칸은
/// 초록색), 필름스트립을 옆으로 넘기면 같이 따라 움직인다.
class _FilmStrip extends StatefulWidget {
  const _FilmStrip({
    required this.places,
    required this.photoForPlace,
    required this.selectedIndex,
    required this.onTap,
    required this.onTagTap,
  });

  final List<FilmRollPlace> places;
  final FilmRollPhoto? Function(FilmRollPlace place) photoForPlace;

  /// 지금 큰 사진이 가리키는 [places] 안의 인덱스 — 그 칸의 카테고리 태그만
  /// 초록색으로 켠다.
  final int selectedIndex;
  final void Function(FilmRollPlace place, FilmRollPhoto? photo) onTap;

  /// 카테고리 태그를 탭했을 때 — 방문 여부와 무관하게 큰 사진만 그 장소로
  /// 스와이프한다(사진 타일 탭과 달리 카메라로 이어지지 않는다).
  final void Function(FilmRollPlace place) onTagTap;

  @override
  State<_FilmStrip> createState() => _FilmStripState();
}

class _FilmStripState extends State<_FilmStrip> {
  static const double _itemWidth = 118;
  static const double _itemHeight = 88;
  static const double _itemGap = ChaerokSpacing.sm;
  static const double _itemRadius = 2;
  static const double _tagGap = ChaerokSpacing.xxs;

  final _tagScrollController = ScrollController();
  final _photoScrollController = ScrollController();
  bool _isSyncingScroll = false;

  @override
  void initState() {
    super.initState();
    _tagScrollController.addListener(
      () => _syncScroll(_tagScrollController, _photoScrollController),
    );
    _photoScrollController.addListener(
      () => _syncScroll(_photoScrollController, _tagScrollController),
    );
  }

  /// 태그 줄과 사진 줄이 같은 칸 너비/간격을 쓰므로 스크롤 오프셋을 그대로
  /// 맞춰도 나란히 정렬된다. 한쪽이 다른 쪽을 갱신하다가 다시 리스너를
  /// 트리거해 무한루프에 빠지지 않도록 플래그로 막는다.
  void _syncScroll(ScrollController from, ScrollController to) {
    if (_isSyncingScroll || !from.hasClients || !to.hasClients) return;
    final target = from.offset.clamp(
      to.position.minScrollExtent,
      to.position.maxScrollExtent,
    );
    if (target == to.offset) return;
    _isSyncingScroll = true;
    to.jumpTo(target);
    _isSyncingScroll = false;
  }

  @override
  void dispose() {
    _tagScrollController.dispose();
    _photoScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: _CategoryTag._height, child: _buildTags()),
        const SizedBox(height: _tagGap),
        ChaerokFilmStripFrame(
          key: const ValueKey('filmStripFrame'),
          child: SizedBox(height: _itemHeight, child: _buildPhotos()),
        ),
      ],
    );
  }

  Widget _buildTags() {
    if (widget.places.isEmpty) return const SizedBox.shrink();
    return ListView.separated(
      controller: _tagScrollController,
      padding: const EdgeInsets.symmetric(horizontal: ChaerokSpacing.xs),
      scrollDirection: Axis.horizontal,
      itemCount: widget.places.length,
      separatorBuilder: (_, _) => const SizedBox(width: _itemGap),
      itemBuilder: (context, index) {
        final place = widget.places[index];
        final isSelected = index == widget.selectedIndex;
        final category = resolvePlaceCategoryGroup(place.category);
        return SizedBox(
          width: _itemWidth,
          child: GestureDetector(
            onTap: () => widget.onTagTap(place),
            child: _CategoryTag(
              label: _categoryLabels[category] ?? '',
              selected: isSelected,
            ),
          ),
        );
      },
    );
  }

  Widget _buildPhotos() {
    if (widget.places.isEmpty) return const SizedBox.shrink();
    return ListView.separated(
      controller: _photoScrollController,
      padding: const EdgeInsets.symmetric(horizontal: ChaerokSpacing.xs),
      scrollDirection: Axis.horizontal,
      itemCount: widget.places.length,
      separatorBuilder: (_, _) => const SizedBox(width: _itemGap),
      itemBuilder: (context, index) {
        final place = widget.places[index];
        final photo = widget.photoForPlace(place);
        return GestureDetector(
          onTap: () => widget.onTap(place, photo),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_itemRadius),
            child: SizedBox(
              width: _itemWidth,
              height: _itemHeight,
              child: photo != null
                  ? Image.file(
                      File(photo.thumbnailPath),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const ColoredBox(color: ChaerokColors.textDisabled),
                    )
                  // 아직 인증(촬영) 전인 빈 프레임. 탭하면 그 장소를 인증하는
                  // 카메라가 열린다.
                  : const ColoredBox(color: ChaerokColors.border),
            ),
          ),
        );
      },
    );
  }
}
