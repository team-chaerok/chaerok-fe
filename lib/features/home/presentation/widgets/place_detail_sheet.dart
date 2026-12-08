import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:chaerok/core/design_system/chaerok_colors.dart';
import 'package:chaerok/core/design_system/chaerok_radius.dart';
import 'package:chaerok/core/design_system/chaerok_shadows.dart';
import 'package:chaerok/core/design_system/chaerok_spacing.dart';
import 'package:chaerok/core/design_system/chaerok_typography.dart';
import 'package:chaerok/data/models/odii_place_guide_response.dart';
import 'package:chaerok/data/models/place_category.dart';
import 'package:chaerok/data/models/place_detail_response.dart';
import 'package:chaerok/data/remote/places_api.dart';
import 'package:chaerok/features/explore/data/bookmark_store.dart';
import 'package:chaerok/features/explore/domain/explore_place.dart';
import 'package:chaerok/features/film_roll/domain/entity/film_roll_photo.dart';
import 'package:chaerok/features/film_roll/domain/entity/film_roll_place.dart';
import 'package:chaerok/features/film_roll/domain/visit_category_progress.dart';
import 'package:chaerok/features/heritage/domain/entity/heritage_guide.dart';
import 'package:chaerok/features/heritage/domain/usecase/load_heritage_guide_use_case.dart';
import 'package:chaerok/features/heritage/presentation/audio/heritage_audio_controller.dart';
import 'package:chaerok/features/heritage/presentation/audio/heritage_audio_player_screen.dart';
import 'package:chaerok/features/heritage/presentation/heritage_script_screen.dart';
import 'package:chaerok/features/heritage/presentation/widgets/heritage_guide_section.dart';
import 'package:chaerok/features/heritage/presentation/widgets/heritage_visit_section.dart';
import 'package:chaerok/features/home/presentation/models/home_card_data.dart';
import 'package:chaerok/features/home/presentation/widgets/place_image.dart';
import 'package:chaerok/shared/widgets/chaerok_heritage_badge.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

const _tag = 'PlaceDetailSheet';

/// 서버가 내려주는 TourAPI 장소 source 값([ExplorePlace]와 같다).
const _tourApiSource = 'TOUR_API';

/// 카테고리 그룹 한글 라벨(해시태그·추천 문구 생성에 쓴다).
const Map<PlaceCategoryGroup, String> _groupLabels = {
  PlaceCategoryGroup.tourism: '관광지',
  PlaceCategoryGroup.food: '식당',
  PlaceCategoryGroup.cafeDessert: '카페·디저트',
};

/// 소분류 한글 라벨. TourAPI/Kakao가 응답에 그대로 주는 값이 아니라, 이 앱이
/// 분류 코드([PlaceCategoryDetail])만으로 직접 만들어 붙이는 표시용 문구다.
const Map<PlaceCategoryDetail, String> _detailLabels = {
  PlaceCategoryDetail.heritage: '문화유산',
  PlaceCategoryDetail.museum: '박물관',
  PlaceCategoryDetail.walk: '산책로',
  PlaceCategoryDetail.market: '전통시장',
  PlaceCategoryDetail.souvenirShop: '기념품',
  PlaceCategoryDetail.nature: '자연명소',
  PlaceCategoryDetail.experience: '체험',
  PlaceCategoryDetail.restaurant: '맛집',
  PlaceCategoryDetail.localFood: '향토음식',
  PlaceCategoryDetail.snackMeal: '분식',
  PlaceCategoryDetail.cafe: '카페',
  PlaceCategoryDetail.bakery: '베이커리',
  PlaceCategoryDetail.dessert: '디저트',
  PlaceCategoryDetail.teaHouse: '찻집',
  PlaceCategoryDetail.snack: '간식',
};

/// 카테고리 그룹별 "이런 분께 추천해요" 문구. TourAPI/Kakao 응답에 없는
/// 값이라 그룹 단위로 간단히 생성한다.
const Map<PlaceCategoryGroup, String> _recommendationByGroup = {
  PlaceCategoryGroup.tourism: '역사와 전통을 좋아하는 분, 사진 남기기 좋아하는 분',
  PlaceCategoryGroup.food: '든든한 한 끼와 그 지역만의 맛을 찾는 분',
  PlaceCategoryGroup.cafeDessert: '여유로운 티타임과 달콤한 디저트를 즐기고 싶은 분',
  PlaceCategoryGroup.unknown: '이 지역을 더 알아가고 싶은 분',
};

/// 큰 사진(또는 필름스트립 칸, 채록길 탐색 카드)을 탭했을 때 여는 장소 상세
/// 바텀시트. [PlaceDetailSheetPlace]의 팩토리로 어느 화면의 장소 모델이든
/// 같은 시트를 띄울 수 있다.
Future<void> showPlaceDetailSheet(
  BuildContext context, {
  required PlaceDetailSheetPlace place,
  List<FilmRollPhoto> photos = const [],
  HeritageVisitInfo? heritageVisit,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: ChaerokColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(ChaerokRadius.lg),
      ),
    ),
    builder: (_) => PlaceDetailSheet(
      place: place,
      photos: photos,
      heritageVisit: heritageVisit,
    ),
  );
}

/// [PlaceDetailSheet]가 화면(필름롤 코스/채록길 탐색)에 무관하게 필요로 하는
/// 필드만 모은 값 객체. 각 화면의 원본 장소 모델([FilmRollPlace]/[ExplorePlace])이
/// 서로 다른 필드 구성을 가져 하나로 합치는 대신, 표시에 필요한 값만 이
/// 어댑터로 변환해 시트를 재사용한다.
class PlaceDetailSheetPlace {
  const PlaceDetailSheetPlace({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.categoryGroup,
    required this.categoryDetail,
    required this.identityKey,
    required this.bookmarkCategoryGroupWire,
    required this.bookmarkSource,
    this.imageUrl,
    this.serverPlaceId,
    this.externalPlaceId,
    this.isHeritageModeEligible = false,
  });

  factory PlaceDetailSheetPlace.fromFilmRollPlace(FilmRollPlace place) {
    final categoryGroup = resolvePlaceCategoryGroup(place.category);
    // 필름롤 장소는 원본 source(TOUR_API/KAKAO 등)를 보관하지 않는다. 다만
    // 서버는 TourAPI 장소에만 heritage=true를 주므로, 유적지면 출처가 TourAPI이고
    // externalPlaceId가 곧 tourContentId다. 이때는 탐색 모드와 같은
    // source·identityKey로 북마크해 「이 장소로 코스 만들기」에도 쓸 수 있게 한다.
    final tourContentId = place.externalPlaceId;
    final isKnownTourApi =
        place.heritage && tourContentId != null && tourContentId.isNotEmpty;
    return PlaceDetailSheetPlace(
      name: place.name,
      address: place.address,
      latitude: place.latitude,
      longitude: place.longitude,
      categoryGroup: categoryGroup,
      categoryDetail: PlaceCategoryDetail.fromWire(place.category),
      // 출처를 모르면 빈 문자열로 두고, 시트는 저장 수단을 숨긴다.
      bookmarkSource: isKnownTourApi ? _tourApiSource : '',
      bookmarkCategoryGroupWire: categoryGroup.wireValue,
      identityKey: isKnownTourApi
          ? 'external:$_tourApiSource:$tourContentId'
          : place.serverPlaceId != null
          ? 'place:${place.serverPlaceId}'
          : place.externalPlaceId != null
          ? 'filmroll-external:${place.externalPlaceId}'
          : 'filmroll-title:${place.name}:${place.address}',
      imageUrl: place.imageUrl,
      serverPlaceId: place.serverPlaceId,
      externalPlaceId: place.externalPlaceId,
      isHeritageModeEligible: place.isHeritageModeEligible,
    );
  }

  factory PlaceDetailSheetPlace.fromExplorePlace(ExplorePlace place) {
    return PlaceDetailSheetPlace(
      name: place.title,
      address: place.address,
      latitude: place.latitude,
      longitude: place.longitude,
      categoryGroup: place.categoryGroup,
      categoryDetail: place.categoryDetail,
      // 탐색 모드는 기존 북마크(BookmarkStore)와 정확히 같은 identityKey/source를
      // 써야 "코스 만들기" 등 기존 흐름과 어긋나지 않는다.
      identityKey: place.identityKey,
      bookmarkSource: place.source,
      bookmarkCategoryGroupWire: place.categoryGroupWire,
      imageUrl: place.imageUrl,
      serverPlaceId: place.serverId,
      externalPlaceId: place.externalPlaceId,
      isHeritageModeEligible: place.isHeritageModeEligible,
    );
  }

  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final PlaceCategoryGroup categoryGroup;
  final PlaceCategoryDetail categoryDetail;
  final String identityKey;
  final String bookmarkCategoryGroupWire;
  final String bookmarkSource;
  final String? imageUrl;
  final int? serverPlaceId;
  final String? externalPlaceId;

  /// 유적지 전용 모드(역사 영역)를 적용할 장소인지. true면 시트가 Heritage·Odii를
  /// 조회해 역사 영역을 보여 준다.
  final bool isHeritageModeEligible;
}

/// 코스 장소 하나의 상세 정보 — 인증한 사진(있으면), 이름·카테고리·주소,
/// 서버에 연결된 장소면 상세 조회로 받아오는 개요/운영시간/전화, 그리고
/// 저장(북마크)·길찾기·지도보기 액션을 보여준다.
class PlaceDetailSheet extends StatefulWidget {
  const PlaceDetailSheet({
    super.key,
    required this.place,
    this.photos = const [],
    this.heritageGuideLoader = const LoadHeritageGuideUseCase(),
    this.heritageVisit,
  });

  final PlaceDetailSheetPlace place;

  /// 역사 영역 조회. 테스트에서 네트워크 없이 주입할 수 있도록 seam으로 뺐다.
  final LoadHeritageGuideUseCase heritageGuideLoader;

  /// 유적지 모드에서 보여 줄 필름롤 방문 기록과 동작. 필름롤 코스 장소로
  /// 열 때만 넘기며, 없으면 방문 기록 카드와 방문 인증 버튼을 숨긴다.
  final HeritageVisitInfo? heritageVisit;

  /// 이 장소에서 촬영된 사진(있으면 대표 사진 대신 촬영 순서대로 보여준다).
  /// 채록길 탐색처럼 필름롤과 무관한 장소는 빈 목록을 넘긴다.
  final List<FilmRollPhoto> photos;

  @override
  State<PlaceDetailSheet> createState() => _PlaceDetailSheetState();
}

class _PlaceDetailSheetState extends State<PlaceDetailSheet> {
  late final List<FilmRollPhoto> _sortedPhotos;
  late final PageController _photoController;
  int _photoIndex = 0;

  bool _isBookmarked = false;
  bool _isTogglingBookmark = false;

  PlaceDetailResponse? _detail;
  bool _isLoadingDetail = false;

  /// 유적지 모드 대상일 때 역사 영역 조회 결과. null이면 아직 조회 중이다.
  HeritageGuideResult? _heritage;

  @override
  void initState() {
    super.initState();
    _sortedPhotos = [...widget.photos]
      ..sort((a, b) => a.sequence.compareTo(b.sequence));
    _photoController = PageController();
    unawaited(_loadBookmarkState());
    unawaited(_loadDetail());
    unawaited(_loadHeritage());
  }

  @override
  void dispose() {
    _photoController.dispose();
    super.dispose();
  }

  String get _identityKey => widget.place.identityKey;

  /// 출처(source)를 아는 장소만 북마크할 수 있다. 출처 없이 저장하면 코스
  /// 만들기에 쓸 수 없는 북마크가 남는다.
  bool get _canBookmark => widget.place.bookmarkSource.isNotEmpty;

  Future<void> _loadBookmarkState() async {
    final bookmarked = await BookmarkStore.instance.isBookmarked(_identityKey);
    if (!mounted) return;
    setState(() => _isBookmarked = bookmarked);
  }

  Future<void> _loadDetail() async {
    final serverPlaceId = widget.place.serverPlaceId;
    if (serverPlaceId == null) return;
    setState(() => _isLoadingDetail = true);
    try {
      final detail = await PlacesApi.getPlaceDetail(serverPlaceId);
      if (!mounted) return;
      setState(() => _detail = detail);
    } catch (e, st) {
      log('장소 상세 조회 실패', name: _tag, error: e, stackTrace: st);
    } finally {
      if (mounted) setState(() => _isLoadingDetail = false);
    }
  }

  /// 유적지 모드 대상이 아니면 역사 영역을 조회하지 않는다.
  bool get _isHeritageCandidate =>
      widget.place.isHeritageModeEligible && widget.place.serverPlaceId != null;

  /// 역사 영역을 보여 주는 중인지(조회 중이거나 유적지로 확인됨).
  bool get _showsHeritage =>
      _isHeritageCandidate && _heritage is! NotHeritageGuide;

  Future<void> _loadHeritage() async {
    if (!_isHeritageCandidate) return;
    final result = await widget.heritageGuideLoader(
      widget.place.serverPlaceId!,
    );
    if (!mounted) return;
    setState(() => _heritage = result);
  }

  /// 시트를 닫은 뒤 [action]을 실행한다. 방문 인증·카메라는 시트를 연 화면의
  /// context에서 진행해야 하므로 먼저 시트를 내린다.
  VoidCallback? _closeThen(VoidCallback? action) {
    if (action == null) return null;
    return () {
      Navigator.of(context).pop();
      action();
    };
  }

  /// [HeritageVisitInfo]의 동작을 시트를 닫은 뒤 실행하도록 감싼다.
  HeritageVisitInfo? get _heritageVisit {
    final visit = widget.heritageVisit;
    if (visit == null) return null;
    return HeritageVisitInfo(
      isVisited: visit.isVisited,
      visitedAt: visit.visitedAt,
      photoCount: visit.photoCount,
      onVerifyVisit: _closeThen(visit.onVerifyVisit),
      onOpenCamera: _closeThen(visit.onOpenCamera),
    );
  }

  /// 오디오 가이드를 재생하고 플레이어(F-04)를 연다. 플레이어를 닫아도
  /// 미니 플레이어(F-06)로 계속 들을 수 있다.
  void _playHeritageAudio(HeritageGuide guide, OdiiAudioGuideResponse audio) {
    final content = guide.content;
    unawaited(
      HeritageAudioController.instance.start(
        HeritageAudioTrack(
          placeId: guide.placeId,
          placeTitle: guide.title,
          audio: audio,
          regionName: guide.regionName,
          imageUrl: guide.imageUrl ?? widget.place.imageUrl,
          script: content is HeritageAudioContent ? content.script : null,
        ),
      ),
    );
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => HeritageAudioPlayerScreen()),
      ),
    );
  }

  void _openHeritageScript(HeritageScriptArgs args) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => HeritageScriptScreen(args: args),
        ),
      ),
    );
  }

  Future<void> _toggleBookmark() async {
    if (_isTogglingBookmark) return;
    setState(() => _isTogglingBookmark = true);
    final place = widget.place;
    final bookmarked = BookmarkedPlace(
      identityKey: _identityKey,
      title: place.name,
      categoryLabel:
          _detailLabels[place.categoryDetail] ??
          _groupLabels[place.categoryGroup] ??
          place.bookmarkCategoryGroupWire,
      categoryGroupWire: place.bookmarkCategoryGroupWire,
      source: place.bookmarkSource,
      latitude: place.latitude,
      longitude: place.longitude,
      serverId: place.serverPlaceId,
      externalPlaceId: place.externalPlaceId,
      imageUrl: place.imageUrl,
    );
    try {
      final result = await BookmarkStore.instance.toggle(bookmarked);
      if (!mounted) return;
      setState(() => _isBookmarked = result);
    } finally {
      if (mounted) setState(() => _isTogglingBookmark = false);
    }
  }

  Future<void> _openExternalUrl(String url) async {
    final uri = Uri.parse(url);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        log('외부 링크 열기 실패(launchUrl=false)', name: _tag);
        _showOpenFailure();
      }
    } catch (e, st) {
      log('외부 링크 열기 실패', name: _tag, error: e, stackTrace: st);
      _showOpenFailure();
    }
  }

  void _showOpenFailure() {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('연결할 수 있는 앱을 찾지 못했어요.')));
  }

  void _openMapView() {
    final place = widget.place;
    final query = Uri.encodeComponent(place.name);
    unawaited(
      _openExternalUrl(
        'https://map.kakao.com/link/map/$query,${place.latitude},${place.longitude}',
      ),
    );
  }

  void _openDirections() {
    final place = widget.place;
    final query = Uri.encodeComponent(place.name);
    unawaited(
      _openExternalUrl(
        'https://map.kakao.com/link/to/$query,${place.latitude},${place.longitude}',
      ),
    );
  }

  void _callPhone(String phone) {
    unawaited(_openExternalUrl('tel:$phone'));
  }

  void _openFullGallery() {
    if (_sortedPhotos.isEmpty) return;
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => _PlacePhotoGalleryScreen(
            photos: _sortedPhotos,
            initialIndex: _photoIndex,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final categoryGroup = place.categoryGroup;
    final detailLabel = _detailLabels[place.categoryDetail];
    final groupLabel = _groupLabels[categoryGroup];
    final tags = <String>{
      if (groupLabel != null) groupLabel,
      if (detailLabel != null) detailLabel,
    }.toList();
    final recommendation =
        _recommendationByGroup[categoryGroup] ??
        _recommendationByGroup[PlaceCategoryGroup.unknown]!;
    final overview = _detail?.overview;
    final openingHours = _detail?.openingHours;
    final phone = _detail?.phone;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: SingleChildScrollView(
          child: AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(
                      vertical: ChaerokSpacing.sm,
                    ),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: ChaerokColors.border,
                      borderRadius: BorderRadius.circular(ChaerokRadius.full),
                    ),
                  ),
                ),
                _buildPhotoArea(place),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    ChaerokSpacing.lg,
                    ChaerokSpacing.md,
                    ChaerokSpacing.lg,
                    ChaerokSpacing.lg,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (tags.isNotEmpty) ...[
                        Wrap(
                          spacing: ChaerokSpacing.xxs,
                          runSpacing: ChaerokSpacing.xxs,
                          children: tags
                              .map((tag) => _TagChip(label: tag))
                              .toList(),
                        ),
                        const SizedBox(height: ChaerokSpacing.xs),
                      ],
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              place.name,
                              style: ChaerokTypography.titleLarge.copyWith(
                                color: ChaerokColors.textPrimary,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          // source를 모르는 장소(bookmarkSource: '')를 북마크하면
                          // BookmarkedPlace.canBuildCourse가 항상 false가 돼,
                          // 나중에 "이 장소로 코스 만들기"가 조용히 막힌다 —
                          // source를 알 때만 저장 수단(하트·저장하기)을 보여준다.
                          if (_canBookmark)
                            IconButton(
                              onPressed: _isTogglingBookmark
                                  ? null
                                  : _toggleBookmark,
                              // 오른쪽 끝을 본문 여백에 맞춘다(기본 패딩이면
                              // 아이콘이 8px 안쪽으로 밀려 보인다).
                              padding: EdgeInsets.zero,
                              alignment: Alignment.centerRight,
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              icon: Icon(
                                _isBookmarked
                                    ? Icons.favorite
                                    : Icons.favorite_border,
                                color: _isBookmarked
                                    ? ChaerokColors.error
                                    : ChaerokColors.textSecondary,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: ChaerokSpacing.md),
                      _InfoCard(
                        rows: [
                          _buildInfoRow(
                            icon: Icons.location_on_outlined,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Text(
                                    place.address,
                                    style: _infoTextStyle,
                                  ),
                                ),
                                const SizedBox(width: ChaerokSpacing.xs),
                                _InlineLinkButton(
                                  onTap: _openMapView,
                                  child: const _MapLinkChip(),
                                ),
                              ],
                            ),
                          ),
                          if (openingHours != null)
                            _buildInfoRow(
                              icon: Icons.access_time,
                              child: Text(openingHours, style: _infoTextStyle),
                            ),
                          if (phone != null)
                            _buildInfoRow(
                              icon: Icons.call_outlined,
                              child: _InlineLinkButton(
                                onTap: () => _callPhone(phone),
                                child: Text(
                                  phone,
                                  style: _infoTextStyle.copyWith(
                                    color: ChaerokColors.primaryDark,
                                    fontWeight: FontWeight.w700,
                                    decoration: TextDecoration.underline,
                                    decorationColor: ChaerokColors.sageDark,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (_showsHeritage) ...[
                        const SizedBox(height: ChaerokSpacing.xl),
                        switch (_heritage) {
                          final HeritageGuide guide => HeritageGuideSection(
                            guide: guide,
                            onReadScript: _openHeritageScript,
                            onPlayAudio: (audio) =>
                                _playHeritageAudio(guide, audio),
                          ),
                          _ => const HeritageGuideSkeleton(),
                        },
                      ] else ...[
                        if (overview != null && overview.isNotEmpty) ...[
                          const SizedBox(height: ChaerokSpacing.xl),
                          const Text(
                            '장소 소개',
                            style: ChaerokTypography.titleMedium,
                          ),
                          const SizedBox(height: ChaerokSpacing.xs),
                          Text(
                            overview,
                            style: ChaerokTypography.bodyMedium.copyWith(
                              color: ChaerokColors.softBrown,
                              height: 1.6,
                            ),
                          ),
                        ] else if (_isLoadingDetail) ...[
                          const SizedBox(height: ChaerokSpacing.md),
                          const Center(
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: ChaerokColors.primary,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: ChaerokSpacing.lg),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(ChaerokSpacing.md),
                          // 시트 배경(surface)과 구분되도록 sageLight를 깐다.
                          // primaryLight는 surface와 거의 같은 색이라 박스가
                          // 보이지 않았다.
                          decoration: BoxDecoration(
                            color: ChaerokColors.sageLight.withValues(
                              alpha: 0.55,
                            ),
                            borderRadius: BorderRadius.circular(
                              ChaerokRadius.lg,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(
                                height: _infoLineHeight,
                                child: Icon(
                                  Icons.eco_outlined,
                                  size: _infoIconSize,
                                  color: ChaerokColors.primaryDark,
                                ),
                              ),
                              const SizedBox(width: ChaerokSpacing.xs),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '이런 분께 추천해요!',
                                      style: ChaerokTypography.bodyMedium
                                          .copyWith(
                                            color: ChaerokColors.primaryDark,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: ChaerokSpacing.xxs),
                                    Text(
                                      recommendation,
                                      style: ChaerokTypography.bodyMedium
                                          .copyWith(
                                            color: ChaerokColors.softBrown,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_showsHeritage) ...[
                        if (_heritageVisit case final visit?) ...[
                          const SizedBox(height: ChaerokSpacing.md),
                          HeritageVisitRecordCard(visit: visit),
                        ],
                        const SizedBox(height: ChaerokSpacing.lg),
                        // 유적지 모드에서는 저장을 제목 옆 하트로 옮겼다.
                        HeritageSheetActions(
                          onDirections: _openDirections,
                          visit: _heritageVisit,
                        ),
                      ] else ...[
                        const SizedBox(height: ChaerokSpacing.xl),
                        Row(
                          children: [
                            if (_canBookmark) ...[
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _isTogglingBookmark
                                      ? null
                                      : _toggleBookmark,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: ChaerokColors.primaryDark,
                                    backgroundColor: _isBookmarked
                                        ? ChaerokColors.sageLight.withValues(
                                            alpha: 0.55,
                                          )
                                        : Colors.white,
                                    minimumSize: const Size(0, _actionHeight),
                                    side: BorderSide(
                                      color: _isBookmarked
                                          ? ChaerokColors.primary
                                          : ChaerokColors.border,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        ChaerokRadius.lg,
                                      ),
                                    ),
                                    textStyle: _actionTextStyle,
                                  ),
                                  icon: Icon(
                                    _isBookmarked
                                        ? Icons.bookmark
                                        : Icons.bookmark_border,
                                    size: 20,
                                  ),
                                  label: const Text('저장하기'),
                                ),
                              ),
                              const SizedBox(width: ChaerokSpacing.xs),
                            ],
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _openDirections,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: ChaerokColors.primaryDark,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  minimumSize: const Size(0, _actionHeight),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      ChaerokRadius.lg,
                                    ),
                                  ),
                                  textStyle: _actionTextStyle,
                                ),
                                icon: const Icon(
                                  Icons.near_me_outlined,
                                  size: 20,
                                ),
                                label: const Text('길찾기'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const double _infoIconSize = 18;

  /// bodyMedium 한 줄 높이(20px). 아이콘을 이 높이에 맞춰 첫 줄과 정렬한다.
  static const double _infoLineHeight = 20;

  static final TextStyle _infoTextStyle = ChaerokTypography.bodyMedium.copyWith(
    color: ChaerokColors.textPrimary,
  );

  static const double _actionHeight = 52;

  static final TextStyle _actionTextStyle = ChaerokTypography.bodyMedium
      .copyWith(fontWeight: FontWeight.w700);

  /// 주소·운영시간·전화 행. 링크가 있는 행(최소 48px)과 없는 행의 높이를
  /// 맞추고, 아이콘·텍스트·링크를 세로 가운데로 정렬한다.
  Widget _buildInfoRow({required IconData icon, required Widget child}) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: ChaerokSpacing.xxs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, size: _infoIconSize, color: ChaerokColors.sageDark),
            const SizedBox(width: ChaerokSpacing.sm),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }

  static const double _photoHeight = 232;

  Widget _buildPhotoArea(PlaceDetailSheetPlace place) {
    final hasLocalPhotos = _sortedPhotos.isNotEmpty;
    return Container(
      height: _photoHeight,
      margin: const EdgeInsets.symmetric(horizontal: ChaerokSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(ChaerokRadius.xl),
        boxShadow: ChaerokShadows.floating,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(ChaerokRadius.xl),
            child: hasLocalPhotos
                ? PageView.builder(
                    controller: _photoController,
                    itemCount: _sortedPhotos.length,
                    onPageChanged: (i) => setState(() => _photoIndex = i),
                    itemBuilder: (context, i) => Image.file(
                      File(_sortedPhotos[i].originalPath),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const ColoredBox(color: ChaerokColors.surface),
                    ),
                  )
                : PlaceImage(
                    imageUrl: place.imageUrl ?? _detail?.firstImageUrl,
                    mood: moodForCategory(place.categoryGroup),
                  ),
          ),
          if (_showsHeritage)
            const Positioned(
              top: ChaerokSpacing.sm,
              left: ChaerokSpacing.sm,
              child: ChaerokHeritageBadge(),
            ),
          if (hasLocalPhotos && _sortedPhotos.length > 1)
            Positioned(
              top: ChaerokSpacing.sm,
              right: ChaerokSpacing.sm,
              child: _PillBadge(
                label: '${_photoIndex + 1} / ${_sortedPhotos.length}',
              ),
            ),
          if (hasLocalPhotos)
            Positioned(
              bottom: ChaerokSpacing.sm,
              right: ChaerokSpacing.sm,
              child: GestureDetector(
                onTap: _openFullGallery,
                child: const _PillBadge(
                  icon: Icons.photo_library_outlined,
                  label: '전체 사진 보기',
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 제목 위에 붙는 카테고리 태그.
class _TagChip extends StatelessWidget {
  const _TagChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: ChaerokSpacing.xs,
        vertical: ChaerokSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: ChaerokColors.sageLight.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(ChaerokRadius.sm),
      ),
      child: Text(
        label,
        style: ChaerokTypography.caption.copyWith(
          color: ChaerokColors.primaryDark,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// 주소·운영시간·전화 행을 하나로 묶는 카드. 행 사이에는 아이콘 너비만큼
/// 들여쓴 구분선을 넣는다.
class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: ChaerokSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(ChaerokRadius.lg),
        border: Border.all(color: ChaerokColors.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                // 아이콘(18) + 간격(12) 만큼 들여 텍스트 시작선에 맞춘다.
                indent: 30,
                color: ChaerokColors.border,
              ),
            rows[i],
          ],
        ],
      ),
    );
  }
}

/// 주소 행 오른쪽의 「지도」 링크.
class _MapLinkChip extends StatelessWidget {
  const _MapLinkChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: ChaerokSpacing.xs,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: ChaerokColors.sageLight.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(ChaerokRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.map_outlined,
            size: 14,
            color: ChaerokColors.primaryDark,
          ),
          const SizedBox(width: ChaerokSpacing.xxs),
          Text(
            '지도',
            style: ChaerokTypography.caption.copyWith(
              color: ChaerokColors.primaryDark,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: ChaerokSpacing.sm,
        vertical: ChaerokSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(ChaerokRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: ChaerokSpacing.xxs),
          ],
          Text(
            label,
            style: ChaerokTypography.caption.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }
}

/// "전체 사진 보기"로 열리는 전체화면 사진 갤러리.
class _PlacePhotoGalleryScreen extends StatefulWidget {
  const _PlacePhotoGalleryScreen({
    required this.photos,
    required this.initialIndex,
  });

  final List<FilmRollPhoto> photos;
  final int initialIndex;

  @override
  State<_PlacePhotoGalleryScreen> createState() =>
      _PlacePhotoGalleryScreenState();
}

class _PlacePhotoGalleryScreenState extends State<_PlacePhotoGalleryScreen> {
  late int _index = widget.initialIndex;
  late final _controller = PageController(initialPage: widget.initialIndex);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _controller,
              itemCount: widget.photos.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) => Center(
                child: Image.file(
                  File(widget.photos[i].originalPath),
                  fit: BoxFit.contain,
                ),
              ),
            ),
            Positioned(
              top: ChaerokSpacing.sm,
              left: ChaerokSpacing.xs,
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close, color: Colors.white),
              ),
            ),
            Positioned(
              top: ChaerokSpacing.md,
              right: ChaerokSpacing.md,
              child: _PillBadge(
                label: '${_index + 1} / ${widget.photos.length}',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 본문 텍스트 사이의 작은 링크("지도에서 보기", 전화번호)가 글자 크기만큼의
/// 좁은 영역만 반응하지 않도록 최소 터치 높이와 눌림 피드백을 준다.
class _InlineLinkButton extends StatelessWidget {
  const _InlineLinkButton({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(ChaerokRadius.sm),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Align(
          alignment: Alignment.centerLeft,
          widthFactor: 1,
          child: child,
        ),
      ),
    );
  }
}
