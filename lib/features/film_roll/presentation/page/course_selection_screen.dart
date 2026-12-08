import 'dart:async';
import 'dart:developer';

import 'package:chaerok/core/design_system/chaerok_colors.dart';
import 'package:chaerok/core/design_system/chaerok_radius.dart';
import 'package:chaerok/core/design_system/chaerok_shadows.dart';
import 'package:chaerok/core/design_system/chaerok_spacing.dart';
import 'package:chaerok/core/design_system/chaerok_typography.dart';
import 'package:chaerok/data/models/api_error.dart';
import 'package:chaerok/data/models/course_create_request.dart';
import 'package:chaerok/data/models/course_place_response.dart';
import 'package:chaerok/data/models/course_place_save_request.dart';
import 'package:chaerok/data/models/course_response.dart';
import 'package:chaerok/data/remote/courses_api.dart';
import 'package:chaerok/data/remote/places_api.dart';
import 'package:chaerok/features/explore/data/bookmark_store.dart';
import 'package:chaerok/features/explore/domain/explore_place.dart';
import 'package:chaerok/features/film_roll/film_roll_module.dart';
import 'package:chaerok/features/film_roll/presentation/page/course_selection_result.dart';
import 'package:chaerok/features/film_roll/presentation/widgets/recommended_course_carousel.dart';
import 'package:chaerok/shared/widgets/chaerok_appbar.dart';
import 'package:chaerok/shared/widgets/chaerok_button.dart';
import 'package:chaerok/shared/widgets/chaerok_heritage_badge.dart';
import 'package:chaerok/shared/widgets/chaerok_loading_indicator.dart';
import 'package:chaerok/shared/widgets/course_map_view.dart';
import 'package:flutter/material.dart';

const _maxCustomCoursePlaces = 3;

/// 추천 코스 지도 영역을 그리는 빌더. 테스트에서 플랫폼 뷰인 카카오맵을 대체한다.
typedef CourseMapBuilder =
    Widget Function(
      BuildContext context,
      List<CoursePlaceResponse> places,
      int? focusOrder,
      ValueChanged<int> onMarkerTap,
    );

/// [CourseSelectionScreen]을 열 때 처음 보여줄 탭.
enum CourseSelectionInitialTab { recommended, custom }

enum _CourseMode { recommended, custom }

enum _CustomPlaceSource { region, search, bookmark }

/// 지역의 추천 코스 후보를 조회해 사용자가 하나를 고르거나, 관광지 목록·검색·
/// 북마크에서 장소를 직접 골라 코스를 만들 수 있는 화면.
///
/// 추천 모드에서 고른 [CourseResponse], 또는 직접 만들기 모드에서 이미
/// `CoursesApi.createCourse`로 생성한 [SelectedCourseResponse]와 원본 장소
/// 목록이 [CourseSelectionResult]에 담겨 `Navigator.pop`으로 반환된다.
/// 필름롤 스냅샷 저장(로컬 DB)은 [filmRollId]를 다시 요구하는 호출부가 맡는다.
/// 이 화면은 [filmRollId]를 직접 만들기 확정 전 변경 차단 여부 사전 확인에만 쓴다.
class CourseSelectionScreen extends StatefulWidget {
  const CourseSelectionScreen({
    super.key,
    required this.regionId,
    required this.filmRollId,
    this.initialTab = CourseSelectionInitialTab.recommended,
    this.initialSelectedPlace,
    this.debugFetchCourses,
    this.debugFetchRegionPlaces,
    this.debugMapBuilder,
  });

  final int regionId;

  /// 직접 만들기 모드 확정 시, 서버에 코스를 생성하기 전에 이미 방문/촬영
  /// 기록이 있어 변경이 차단될지 미리 확인하는 데 쓴다(§ 위험요소 참고).
  final String filmRollId;
  final CourseSelectionInitialTab initialTab;

  /// 북마크 카드의 "이 장소로 코스 만들기" 진입점에서 미리 담아 둘 장소.
  final ExplorePlace? initialSelectedPlace;

  /// 테스트용: 지정하면 추천 코스 조회를 API 대신 이 함수로 대체한다.
  final Future<List<CourseResponse>> Function()? debugFetchCourses;

  /// 테스트용: 지정하면 직접 만들기의 지역 관광지 조회를 API 대신 이 함수로 대체한다.
  final Future<List<ExplorePlace>> Function()? debugFetchRegionPlaces;

  /// 테스트용: 지정하면 지도 영역을 카카오맵 대신 이 빌더로 그린다.
  final CourseMapBuilder? debugMapBuilder;

  @override
  State<CourseSelectionScreen> createState() => _CourseSelectionScreenState();
}

class _CourseSelectionScreenState extends State<CourseSelectionScreen> {
  static const _tag = 'CourseSelectionScreen';

  // 추천 모드 상태.
  bool _isLoading = true;
  String? _errorMessage;
  List<CourseResponse> _courses = const [];

  /// 캐러셀에서 지금 보고 있는 추천 코스. 확정은 하단 버튼으로만 한다.
  int _selectedCourseIndex = 0;

  /// 지도가 강조 중인 장소의 코스 내 순번(1부터). 없으면 코스 전체를 보여준다.
  int? _focusedPlaceOrder;

  late _CourseMode _mode;

  // 직접 만들기 모드 상태.
  _CustomPlaceSource _customSource = _CustomPlaceSource.region;
  bool _isLoadingRegionPlaces = false;
  String? _regionPlacesError;
  List<ExplorePlace> _regionPlaces = const [];
  List<ExplorePlace> _searchResults = const [];
  String _searchKeyword = '';
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  int _searchRequestId = 0;
  List<BookmarkedPlace> _bookmarkedPlaces = const [];
  String? _bookmarkedPlacesError;
  final List<ExplorePlace> _selectedPlaces = [];

  /// [_selectedPlaces]를 지도용으로 변환한 목록. 선택이 바뀔 때만 새로 만들어,
  /// 무관한 setState(검색어 입력 등)에서 지도가 다시 그려지지 않게 한다.
  List<CoursePlaceResponse> _selectedMapPlaces = const [];

  /// 직접 만들기 지도에서 강조 중인 선택 장소의 순번(1부터). 없으면 전체 보기.
  int? _customFocusOrder;
  bool _isCreatingCustomCourse = false;

  // 추천 코스 확정(서버 장소 확보) 중 여부.
  bool _isConfirmingCourse = false;

  /// 직접 만들기 장소 담기 시트. 접힘(지도를 크게)과 펼침(목록을 길게) 두
  /// 단계만 둔다(Figma C-04′).
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  static const double _sheetCollapsedHeight = 344;
  static const double _sheetExpandedHeight = 552;

  /// 시트 손잡이·헤더를 끌 때 높이 비율을 계산하려고, 마지막으로 그린 본문
  /// 높이와 시트 비율 범위를 기억한다.
  double _sheetBodyHeight = 1;
  double _sheetMinSize = 0.5;
  double _sheetMaxSize = 0.8;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialTab == CourseSelectionInitialTab.custom
        ? _CourseMode.custom
        : _CourseMode.recommended;

    final initialPlace = widget.initialSelectedPlace;
    if (initialPlace != null) {
      _selectedPlaces.add(initialPlace);
      _syncSelectedMapPlaces();
      _customSource = _CustomPlaceSource.bookmark;
    }

    unawaited(_fetchCourses());
    if (_mode == _CourseMode.custom) {
      unawaited(_loadRegionPlaces());
      unawaited(_loadBookmarkedPlaces());
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _sheetController.dispose();
    super.dispose();
  }

  Future<void> _fetchCourses() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final debugFetch = widget.debugFetchCourses;
      final courses = debugFetch != null
          ? await debugFetch()
          : (await CoursesApi.getRecommendedCourses(widget.regionId)).courses;

      if (!mounted) return;
      setState(() {
        _courses = courses;
        _selectedCourseIndex = 0;
        _focusedPlaceOrder = null;
        _isLoading = false;
      });
    } catch (e, st) {
      log('추천 코스 조회 실패', name: _tag, error: e, stackTrace: st);

      if (!mounted) return;
      setState(() {
        _errorMessage = apiErrorMessage(e);
        _isLoading = false;
      });
    }
  }

  /// 추천 코스를 확정한다. 응답의 카카오 소싱 장소는 이 시점까지 `placeId`가
  /// 없다(서버 DB에 아직 없음) — 커스텀 코스와 마찬가지로 `createCourse`를
  /// 호출해 그 자리에서 장소를 찾거나 만들고, 응답의 실제 placeId를 채워
  /// 넣은 뒤 확정한다. 이 값을 그대로 두면 서버엔 place row가 없어 그
  /// 장소의 방문 인증이 영원히 동기화되지 않는다.
  Future<void> _onCourseSelected(CourseResponse course) async {
    if (_isConfirmingCourse) return;
    setState(() => _isConfirmingCourse = true);
    try {
      // createCourse는 서버의 기존 ACTIVE 코스를 조용히 INACTIVE 처리하고
      // 새로 만든다. 이미 방문/촬영 기록이 있어 로컬 확정(selectCourse)이
      // 어차피 막힐 상황이면, 서버 상태만 먼저 바뀌어 로컬/서버가 어긋나지
      // 않도록 호출 전에 미리 확인해 막는다(직접 만들기와 동일한 정책).
      final isBlocked = await FilmRollModule.instance.filmRollRepository
          .hasVisitOrPhotoRecords(widget.filmRollId);
      if (isBlocked) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('이미 방문/촬영 기록이 있어 코스를 변경할 수 없습니다.')),
        );
        return;
      }

      // createCourse는 서버의 기존 ACTIVE 코스를 조용히 INACTIVE 처리하고
      // 새로 만든다. 방문/촬영 기록이 없어 위 확인은 통과했더라도, 이미
      // 만들어 둔 코스가 있다면(아직 하나도 인증하지 않은 상태) 사용자
      // 동의 없이 조용히 대체되지 않도록 직접 만들기와 동일하게 확인한다.
      final hasActiveCourse = await _hasActiveCourse();
      if (hasActiveCourse) {
        if (!mounted) return;
        final confirmed = await _showReplaceActiveCourseDialog();
        if (confirmed != true) return;
      }
      if (!mounted) return;

      final resolved = await CoursesApi.createCourse(
        CourseCreateRequest(
          regionId: widget.regionId,
          title: course.title,
          places: [
            for (final place in course.places)
              CoursePlaceSaveRequest(
                placeId: place.placeId,
                externalPlaceId: place.externalPlaceId,
                source: place.source,
                title: place.title,
                categoryGroup: place.categoryGroup,
                categoryDetail: place.categoryDetail,
                address: place.address,
                latitude: place.latitude,
                longitude: place.longitude,
                placeUrl: place.placeUrl,
              ),
          ],
        ),
      );
      if (!mounted) return;

      final resolvedPlaces = [...resolved.places]
        ..sort((a, b) => a.sequence.compareTo(b.sequence));
      // sequence로 index-정렬해 매칭하는 건 응답 장소 수가 요청 장소 수와
      // 정확히 같고 sequence 값이 서로 겹치지 않을 때만 안전하다. 어긋나면
      // 잘못된 placeId를 엉뚱한 장소에 붙이는 대신 매칭하지 않는다(직접
      // 만들기의 [SelectCustomCourseUseCase]와 동일한 정책).
      final isFullyResolved =
          resolvedPlaces.length == course.places.length &&
          resolvedPlaces.map((p) => p.sequence).toSet().length ==
              resolvedPlaces.length;
      final mergedPlaces = [
        for (var i = 0; i < course.places.length; i++)
          if (isFullyResolved)
            course.places[i].copyWithPlaceId(
              resolvedPlaces[i].placeId,
              heritage: resolvedPlaces[i].heritage,
            )
          else
            course.places[i],
      ];

      Navigator.of(context).pop(
        CourseSelectionResult.recommended(
          CourseResponse(
            title: course.title,
            score: course.score,
            places: mergedPlaces,
          ),
        ),
      );
    } catch (e, st) {
      log('추천 코스 확정 실패', name: _tag, error: e, stackTrace: st);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _isConfirmingCourse = false);
    }
  }

  void _onCoursePageChanged(int index) {
    setState(() {
      _selectedCourseIndex = index;
      _focusedPlaceOrder = null;
    });
  }

  /// 같은 장소를 다시 탭하면 강조를 풀고 코스 전체 보기로 돌아간다.
  void _onFocusPlace(int order) {
    setState(() {
      _focusedPlaceOrder = _focusedPlaceOrder == order ? null : order;
    });
  }

  void _onModeChanged(_CourseMode mode) {
    if (mode == _mode) return;
    setState(() => _mode = mode);
    if (mode == _CourseMode.custom &&
        _regionPlaces.isEmpty &&
        !_isLoadingRegionPlaces) {
      unawaited(_loadRegionPlaces());
      unawaited(_loadBookmarkedPlaces());
    }
  }

  Future<void> _loadRegionPlaces() async {
    setState(() {
      _isLoadingRegionPlaces = true;
      _regionPlacesError = null;
    });
    try {
      final debugFetch = widget.debugFetchRegionPlaces;
      final places = debugFetch != null
          ? await debugFetch()
          : (await PlacesApi.getPlaces(
              widget.regionId,
            )).map(ExplorePlace.fromListResponse).toList();
      if (!mounted) return;
      setState(() {
        _regionPlaces = places;
        _isLoadingRegionPlaces = false;
      });
    } catch (e, st) {
      log('관광지 목록 조회 실패', name: _tag, error: e, stackTrace: st);
      if (!mounted) return;
      setState(() {
        _regionPlacesError = apiErrorMessage(e);
        _isLoadingRegionPlaces = false;
      });
    }
  }

  Future<void> _loadBookmarkedPlaces() async {
    try {
      final places = await BookmarkStore.instance.list();
      if (!mounted) return;
      setState(() {
        _bookmarkedPlaces = places;
        _bookmarkedPlacesError = null;
      });
    } catch (e, st) {
      log('북마크 목록 조회 실패', name: _tag, error: e, stackTrace: st);
      if (!mounted) return;
      setState(() => _bookmarkedPlacesError = apiErrorMessage(e));
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_search(value.trim()));
    });
  }

  Future<void> _search(String keyword) async {
    setState(() => _searchKeyword = keyword);
    if (keyword.isEmpty) {
      setState(() => _searchResults = const []);
      return;
    }

    final requestId = ++_searchRequestId;
    try {
      final results = await PlacesApi.searchPlaces(
        regionId: widget.regionId,
        keyword: keyword,
      );
      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _searchResults = results
            .map(ExplorePlace.fromSearchResponse)
            .toList(growable: false);
      });
    } catch (e, st) {
      log('장소 검색 실패', name: _tag, error: e, stackTrace: st);
      if (!mounted || requestId != _searchRequestId) return;
      setState(() => _searchResults = const []);
    }
  }

  int? _selectedOrderOf(ExplorePlace place) {
    final index = _selectedPlaces.indexWhere(
      (p) => p.identityKey == place.identityKey,
    );
    return index == -1 ? null : index + 1;
  }

  void _onTogglePlace(ExplorePlace place) {
    final index = _selectedPlaces.indexWhere(
      (p) => p.identityKey == place.identityKey,
    );
    if (index != -1) {
      setState(() {
        _selectedPlaces.removeAt(index);
        _syncSelectedMapPlaces();
        _customFocusOrder = null;
      });
      return;
    }
    if (_selectedPlaces.length >= _maxCustomCoursePlaces) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('코스는 최대 $_maxCustomCoursePlaces곳까지 담을 수 있어요'),
        ),
      );
      return;
    }
    setState(() {
      _selectedPlaces.add(place);
      _syncSelectedMapPlaces();
      // 방금 담은 장소를 지도에서 바로 확인할 수 있게 그곳을 비춘다.
      _customFocusOrder = _selectedPlaces.length;
    });
  }

  void _syncSelectedMapPlaces() {
    _selectedMapPlaces = [
      for (final place in _selectedPlaces)
        CoursePlaceResponse(
          source: place.source,
          title: place.title,
          categoryGroup: place.categoryGroupWire,
          address: place.address,
          latitude: place.latitude,
          longitude: place.longitude,
        ),
    ];
  }

  /// 같은 장소를 다시 탭하면 강조를 풀고 선택한 장소 전체 보기로 돌아간다.
  void _onFocusCustomPlace(int order) {
    setState(() {
      _customFocusOrder = _customFocusOrder == order ? null : order;
    });
  }

  /// 담은 장소 칩을 길게 눌러 끌어 놓았을 때 순서를 바꾼다.
  /// [ReorderableListView] 규칙대로, 뒤로 옮기면 [newIndex]가 한 칸 크게 온다.
  void _onReorderSelected(int oldIndex, int newIndex) {
    final target = newIndex > oldIndex ? newIndex - 1 : newIndex;
    if (target == oldIndex) return;
    setState(() {
      final place = _selectedPlaces.removeAt(oldIndex);
      _selectedPlaces.insert(target, place);
      _syncSelectedMapPlaces();
      _customFocusOrder = null;
    });
  }

  void _onSourceSelected(_CustomPlaceSource source) {
    setState(() => _customSource = source);
    // 검색은 결과 목록을 넓게 봐야 하므로 시트를 펼친다.
    if (source == _CustomPlaceSource.search) _animateSheetTo(_sheetMaxSize);
  }

  void _onSheetDragUpdate(DragUpdateDetails details) {
    if (!_sheetController.isAttached) return;
    final delta = (details.primaryDelta ?? 0) / _sheetBodyHeight;
    _sheetController.jumpTo(
      (_sheetController.size - delta).clamp(_sheetMinSize, _sheetMaxSize),
    );
  }

  void _onSheetDragEnd(DragEndDetails details) {
    if (!_sheetController.isAttached) return;
    final velocity = details.primaryVelocity ?? 0;
    final middle = (_sheetMinSize + _sheetMaxSize) / 2;
    final expand = velocity.abs() > 300
        ? velocity < 0
        : _sheetController.size >= middle;
    _animateSheetTo(expand ? _sheetMaxSize : _sheetMinSize);
  }

  void _animateSheetTo(double size) {
    if (!_sheetController.isAttached) return;
    unawaited(
      _sheetController.animateTo(
        size,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      ),
    );
  }

  Future<void> _onConfirmCustomCourse() async {
    if (_selectedPlaces.isEmpty || _isCreatingCustomCourse) return;

    setState(() => _isCreatingCustomCourse = true);
    try {
      // 커스텀 코스는 매번 서버가 새 courseId를 발급하므로, 이미 방문/촬영
      // 기록이 있는 필름롤이면 항상 CourseChangeBlockedException으로
      // 차단된다. 이 판정은 로컬 확정 시점(호출부의 selectCustomCourse)에야
      // 내려지는데, 그때는 이미 서버 ACTIVE 코스가 생성/대체된 뒤라 서버와
      // 로컬이 어긋난다. createCourse를 호출하기 전에 미리 확인해 막는다.
      final isBlocked = await FilmRollModule.instance.filmRollRepository
          .hasVisitOrPhotoRecords(widget.filmRollId);
      if (isBlocked) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('이미 방문/촬영 기록이 있어 코스를 변경할 수 없습니다.')),
        );
        return;
      }

      final hasActiveCourse = await _hasActiveCourse();
      if (hasActiveCourse) {
        if (!mounted) return;
        final confirmed = await _showReplaceActiveCourseDialog();
        if (confirmed != true) return;
      }
      if (!mounted) return;

      final selectedPlaces = List<ExplorePlace>.of(_selectedPlaces);
      final response = await CoursesApi.createCourse(
        CourseCreateRequest(
          regionId: widget.regionId,
          title: '${selectedPlaces.first.title} 코스',
          places: [
            for (final place in selectedPlaces)
              CoursePlaceSaveRequest(
                placeId: place.serverId,
                externalPlaceId: place.externalPlaceId,
                source: place.source,
                title: place.title,
                categoryGroup: place.categoryGroupWire,
                categoryDetail: place.categoryDetailLabel,
                address: place.address.isEmpty ? null : place.address,
                latitude: place.latitude,
                longitude: place.longitude,
              ),
          ],
        ),
      );
      if (!mounted) return;
      Navigator.of(
        context,
      ).pop(CourseSelectionResult.custom(response, selectedPlaces));
    } catch (e, st) {
      log('커스텀 코스 생성 실패', name: _tag, error: e, stackTrace: st);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _isCreatingCustomCourse = false);
    }
  }

  /// 현재 ACTIVE 코스가 있는지 확인한다. 조회에 실패하면(예: 아직 하나도
  /// 없어 404) 없는 것으로 간주해 대체 확인 없이 바로 진행한다 — 서버가
  /// 어차피 기존 ACTIVE 코스를 안전하게 대체하므로, 확인 여부 판단 실패가
  /// 코스 생성 자체를 막지는 않는다.
  Future<bool> _hasActiveCourse() async {
    try {
      final active = await CoursesApi.getActiveCourse();
      return active.placeCount > 0;
    } catch (e, st) {
      log('ACTIVE 코스 조회 실패', name: _tag, error: e, stackTrace: st);
      return false;
    }
  }

  Future<bool?> _showReplaceActiveCourseDialog() {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('기존에 만든 코스를 대체할까요?'),
        content: const Text('이미 만들어 둔 코스가 있어요. 새로 만들면 기존 코스는 사라져요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('대체하기'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ChaerokColors.background,
      appBar: const ChaerokAppbar(title: '코스 선택'),
      body: Stack(
        children: [
          Positioned.fill(
            child: _mode == _CourseMode.recommended
                ? _buildRecommendedBody()
                : _buildCustomBody(),
          ),
          // 모드 전환은 지도 위에 떠 있는 작은 알약 탭으로 둔다(Figma C′).
          Positioned(
            top: ChaerokSpacing.sm,
            left: 0,
            right: 0,
            child: Center(
              child: _FloatingModeSwitch(
                isRecommended: _mode == _CourseMode.recommended,
                onRecommended: () => _onModeChanged(_CourseMode.recommended),
                onCustom: () => _onModeChanged(_CourseMode.custom),
              ),
            ),
          ),
          if (_isConfirmingCourse)
            const ColoredBox(
              color: Color(0x66000000),
              child: Center(child: ChaerokLoadingIndicator()),
            ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────
  // 추천 코스 (Figma C-03′)
  // ─────────────────────────────────────────────────────────────────────

  /// 하단 확정 바 높이(버튼 56 + 위아래 여백). 안전 영역은 따로 더한다.
  static const double _confirmBarHeight = 56 + ChaerokSpacing.md * 2;

  Widget _buildRecommendedBody() {
    if (_isLoading) {
      return const Center(child: ChaerokLoadingIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ChaerokSpacing.xxl,
              ),
              child: Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: ChaerokTypography.bodyMedium.copyWith(
                  color: ChaerokColors.error,
                ),
              ),
            ),
            const SizedBox(height: ChaerokSpacing.sm),
            TextButton(onPressed: _fetchCourses, child: const Text('다시 시도')),
          ],
        ),
      );
    }

    if (_courses.isEmpty) {
      return const Center(
        child: Text('추천 코스가 없어요', style: ChaerokTypography.bodyMedium),
      );
    }

    final selectedCourse = _courses[_selectedCourseIndex];
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    // 지도는 화면 전체에 깔고, 카드·확정 바가 덮는 높이를 지도에 알려
    // 코스를 맞출 때 마커가 그 아래로 숨지 않게 한다.
    final coveredHeight =
        _confirmBarHeight +
        safeBottom +
        RecommendedCourseCarousel.height +
        ChaerokSpacing.md +
        ChaerokSpacing.sm;
    return Stack(
      children: [
        Positioned.fill(
          child: _buildCourseMap(selectedCourse, bottomInset: coveredHeight),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_courses.length > 1)
                _PageDots(count: _courses.length, index: _selectedCourseIndex),
              const SizedBox(height: ChaerokSpacing.xxs),
              RecommendedCourseCarousel(
                courses: _courses,
                selectedIndex: _selectedCourseIndex,
                focusedPlaceOrder: _focusedPlaceOrder,
                onPageChanged: _onCoursePageChanged,
                onPlaceTap: _onFocusPlace,
              ),
              _ConfirmBar(
                child: ChaerokButton(
                  text: '이 코스로 시작하기',
                  isLoading: _isConfirmingCourse,
                  onPressed: () => _onCourseSelected(selectedCourse),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCourseMap(CourseResponse course, {double bottomInset = 0}) {
    final builder = widget.debugMapBuilder;
    if (builder != null) {
      return builder(context, course.places, _focusedPlaceOrder, _onFocusPlace);
    }
    return CourseMapView(
      places: course.places,
      focusOrder: _focusedPlaceOrder,
      onMarkerTap: _onFocusPlace,
      bottomInset: bottomInset,
    );
  }

  // ─────────────────────────────────────────────────────────────────────
  // 직접 만들기 (Figma C-04′)
  // ─────────────────────────────────────────────────────────────────────

  Widget _buildCustomBody() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        _sheetBodyHeight = height <= 0 ? 1 : height;
        _sheetMinSize = (_sheetCollapsedHeight / _sheetBodyHeight).clamp(
          0.3,
          0.9,
        );
        _sheetMaxSize = (_sheetExpandedHeight / _sheetBodyHeight).clamp(
          _sheetMinSize,
          0.92,
        );
        return Stack(
          children: [
            // 지도는 화면 전체에 깔고, 접힌 시트가 덮는 높이를 지도에 알린다.
            // 시트를 펼치면 목록을 보는 중이므로 카메라는 다시 맞추지 않는다.
            Positioned.fill(
              child: _buildCustomMap(
                bottomInset: _sheetMinSize * _sheetBodyHeight,
              ),
            ),
            DraggableScrollableSheet(
              controller: _sheetController,
              initialChildSize: _sheetMinSize,
              minChildSize: _sheetMinSize,
              maxChildSize: _sheetMaxSize,
              snap: true,
              builder: (context, scrollController) =>
                  _buildCustomSheet(scrollController),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCustomMap({double bottomInset = 0}) {
    final builder = widget.debugMapBuilder;
    if (builder != null && _selectedMapPlaces.isNotEmpty) {
      return builder(
        context,
        _selectedMapPlaces,
        _customFocusOrder,
        _onFocusCustomPlace,
      );
    }
    return ColoredBox(
      color: ChaerokColors.sageLight,
      child: CourseMapView(
        places: _selectedMapPlaces,
        focusOrder: _customFocusOrder,
        onMarkerTap: _onFocusCustomPlace,
        emptyMessage: '아래에서 장소를 고르면\n지도에 순서대로 표시돼요',
        bottomInset: bottomInset,
      ),
    );
  }

  Widget _buildCustomSheet(ScrollController scrollController) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: ChaerokColors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ChaerokSpacing.lg),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x24324D3E),
            blurRadius: 18,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            // 손잡이와 헤더를 끌어 시트를 접고 펼친다. 목록을 스크롤해도 펼쳐진다.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: _onSheetDragUpdate,
              onVerticalDragEnd: _onSheetDragEnd,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  ChaerokSpacing.md,
                  ChaerokSpacing.xs,
                  ChaerokSpacing.md,
                  0,
                ),
                child: Column(
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: ChaerokColors.border,
                        borderRadius: BorderRadius.circular(ChaerokRadius.full),
                      ),
                    ),
                    const SizedBox(height: ChaerokSpacing.sm),
                    Row(
                      children: [
                        Text(
                          '장소 담기',
                          style: ChaerokTypography.bodyMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        for (final source in _CustomPlaceSource.values) ...[
                          const SizedBox(width: 6),
                          _SourceChip(
                            label: _sourceLabel(source),
                            isSelected: _customSource == source,
                            onTap: () => _onSourceSelected(source),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_customSource == _CustomPlaceSource.search)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  ChaerokSpacing.md,
                  ChaerokSpacing.sm,
                  ChaerokSpacing.md,
                  0,
                ),
                child: _buildSearchField(),
              ),
            Expanded(child: _buildSourceList(scrollController)),
            _buildCustomFooter(),
          ],
        ),
      ),
    );
  }

  String _sourceLabel(_CustomPlaceSource source) => switch (source) {
    _CustomPlaceSource.region => '관광지',
    _CustomPlaceSource.search => '검색',
    _CustomPlaceSource.bookmark => '북마크',
  };

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      onChanged: _onSearchChanged,
      textInputAction: TextInputAction.search,
      style: ChaerokTypography.bodyMedium,
      decoration: InputDecoration(
        isDense: true,
        hintText: '장소 검색',
        prefixIcon: const Icon(Icons.search, size: 20),
        filled: true,
        fillColor: ChaerokColors.background,
        contentPadding: const EdgeInsets.symmetric(vertical: ChaerokSpacing.sm),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ChaerokRadius.md),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildSourceList(ScrollController scrollController) {
    return switch (_customSource) {
      _CustomPlaceSource.region => _buildRegionPlacesList(scrollController),
      _CustomPlaceSource.search => _buildSearchResultsList(scrollController),
      _CustomPlaceSource.bookmark => _buildBookmarkedPlacesList(
        scrollController,
      ),
    };
  }

  /// 시트 목록 자리의 안내(로딩·오류·빈 상태). 시트의 [scrollController]를
  /// 쓰는 스크롤 뷰로 감싸야 목록이 없을 때도 시트를 끌어 접고 펼칠 수 있다.
  Widget _sheetMessage(ScrollController scrollController, Widget child) {
    return CustomScrollView(
      controller: scrollController,
      slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
    );
  }

  Widget _buildRegionPlacesList(ScrollController scrollController) {
    if (_isLoadingRegionPlaces) {
      return _sheetMessage(
        scrollController,
        const Center(child: ChaerokLoadingIndicator()),
      );
    }
    if (_regionPlacesError != null) {
      return _sheetMessage(
        scrollController,
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _regionPlacesError!,
                style: ChaerokTypography.bodyMedium.copyWith(
                  color: ChaerokColors.error,
                ),
              ),
              const SizedBox(height: ChaerokSpacing.sm),
              TextButton(
                onPressed: _loadRegionPlaces,
                child: const Text('다시 시도'),
              ),
            ],
          ),
        ),
      );
    }
    return _buildPlacePickerList(
      _regionPlaces,
      scrollController,
      emptyLabel: '이 지역의 관광지 정보가 없어요',
    );
  }

  Widget _buildSearchResultsList(ScrollController scrollController) {
    if (_searchKeyword.isEmpty) {
      return _sheetMessage(
        scrollController,
        const Center(
          child: Text('장소를 검색해 보세요', style: ChaerokTypography.bodyMedium),
        ),
      );
    }
    return _buildPlacePickerList(
      _searchResults,
      scrollController,
      emptyLabel: '검색 결과가 없어요',
    );
  }

  Widget _buildBookmarkedPlacesList(ScrollController scrollController) {
    if (_bookmarkedPlacesError != null) {
      return _sheetMessage(
        scrollController,
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _bookmarkedPlacesError!,
                style: ChaerokTypography.bodyMedium.copyWith(
                  color: ChaerokColors.error,
                ),
              ),
              const SizedBox(height: ChaerokSpacing.sm),
              TextButton(
                onPressed: _loadBookmarkedPlaces,
                child: const Text('다시 시도'),
              ),
            ],
          ),
        ),
      );
    }

    final usable = <ExplorePlace>[];
    var excludedCount = 0;
    for (final place in _bookmarkedPlaces) {
      if (place.canBuildCourse) {
        usable.add(ExplorePlace.fromBookmarkedPlace(place));
      } else {
        excludedCount++;
      }
    }

    // 필드 보강(categoryGroupWire/source 등) 이전에 저장된 북마크는
    // canBuildCourse가 false라 조용히 제외되는데, 그러면 실제로는 북마크가
    // 있는데도 "없어요"만 보여 사용자가 원인을 알 수 없다. 제외된 개수를 알린다.
    if (usable.isEmpty) {
      return _sheetMessage(
        scrollController,
        Center(
          child: Text(
            excludedCount > 0
                ? '코스에 사용할 수 없는 북마크 $excludedCount곳은 다시 북마크해 주세요'
                : '북마크한 장소가 없어요',
            textAlign: TextAlign.center,
            style: ChaerokTypography.bodyMedium,
          ),
        ),
      );
    }

    if (excludedCount == 0) {
      return _buildPlacePickerList(
        usable,
        scrollController,
        emptyLabel: '북마크한 장소가 없어요',
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ChaerokSpacing.md,
            vertical: ChaerokSpacing.xs,
          ),
          child: Text(
            '코스에 사용할 수 없는 북마크 $excludedCount곳은 제외했어요. 다시 북마크해 주세요.',
            style: ChaerokTypography.caption.copyWith(
              color: ChaerokColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: _buildPlacePickerList(
            usable,
            scrollController,
            emptyLabel: '북마크한 장소가 없어요',
          ),
        ),
      ],
    );
  }

  Widget _buildPlacePickerList(
    List<ExplorePlace> places,
    ScrollController scrollController, {
    required String emptyLabel,
  }) {
    if (places.isEmpty) {
      return _sheetMessage(
        scrollController,
        Center(child: Text(emptyLabel, style: ChaerokTypography.bodyMedium)),
      );
    }
    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.symmetric(
        horizontal: ChaerokSpacing.md,
        vertical: ChaerokSpacing.xs,
      ),
      itemCount: places.length,
      itemBuilder: (context, index) {
        final place = places[index];
        return _PlacePickerTile(
          place: place,
          selectedOrder: _selectedOrderOf(place),
          onTap: () => _onTogglePlace(place),
        );
      },
    );
  }

  /// 담은 장소 칩과 확정 버튼. 시트를 접어도 펼쳐도 항상 아래에 고정된다.
  Widget _buildCustomFooter() {
    final count = _selectedPlaces.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        ChaerokSpacing.md,
        ChaerokSpacing.sm,
        ChaerokSpacing.md,
        ChaerokSpacing.md,
      ),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: ChaerokColors.border)),
      ),
      child: Column(
        children: [
          _SelectedPlacesTray(
            places: _selectedPlaces,
            maxCount: _maxCustomCoursePlaces,
            focusedOrder: _customFocusOrder,
            onTap: _onFocusCustomPlace,
            onRemove: _onTogglePlace,
            onReorder: _onReorderSelected,
          ),
          const SizedBox(height: ChaerokSpacing.sm),
          ChaerokButton(
            text: count == 0
                ? '이 장소들로 코스 만들기'
                : '이 장소들로 코스 만들기 ($count/$_maxCustomCoursePlaces)',
            isEnabled: count > 0,
            isLoading: _isCreatingCustomCourse,
            onPressed: _onConfirmCustomCourse,
          ),
        ],
      ),
    );
  }
}

/// 지도 위에 떠 있는 「추천 코스 / 직접 만들기」 전환 탭.
class _FloatingModeSwitch extends StatelessWidget {
  const _FloatingModeSwitch({
    required this.isRecommended,
    required this.onRecommended,
    required this.onCustom,
  });

  final bool isRecommended;
  final VoidCallback onRecommended;
  final VoidCallback onCustom;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      padding: const EdgeInsets.all(ChaerokSpacing.xxs),
      decoration: BoxDecoration(
        color: ChaerokColors.surface,
        borderRadius: BorderRadius.circular(ChaerokRadius.full),
        border: Border.all(color: ChaerokColors.border),
        boxShadow: ChaerokShadows.floating,
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeSegment(
              label: '추천 코스',
              isSelected: isRecommended,
              onTap: onRecommended,
            ),
          ),
          const SizedBox(width: ChaerokSpacing.xxs),
          Expanded(
            child: _ModeSegment(
              label: '직접 만들기',
              isSelected: !isRecommended,
              onTap: onCustom,
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeSegment extends StatelessWidget {
  const _ModeSegment({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? ChaerokColors.primaryDark : Colors.transparent,
      shape: const StadiumBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: SizedBox(
          height: 36,
          child: Center(
            child: Text(
              label,
              style: ChaerokTypography.caption.copyWith(
                color: isSelected ? Colors.white : ChaerokColors.textSecondary,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 추천 코스 카드의 현재 위치 표시.
class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == index ? 16 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == index
                  ? ChaerokColors.primaryDark
                  : ChaerokColors.border,
              borderRadius: BorderRadius.circular(ChaerokRadius.full),
            ),
          ),
      ],
    );
  }
}

/// 지도·카드와 겹치지 않는 하단 고정 확정 바.
class _ConfirmBar extends StatelessWidget {
  const _ConfirmBar({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(ChaerokSpacing.md),
      decoration: const BoxDecoration(
        color: ChaerokColors.surface,
        border: Border(top: BorderSide(color: ChaerokColors.border)),
      ),
      child: SafeArea(top: false, child: child),
    );
  }
}

/// 시트 헤더의 목록 소스 칩(관광지 · 검색 · 북마크).
class _SourceChip extends StatelessWidget {
  const _SourceChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? ChaerokColors.primaryDark : ChaerokColors.sageLight,
      shape: const StadiumBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ChaerokSpacing.sm),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: ChaerokTypography.caption.copyWith(
                  color: isSelected ? Colors.white : ChaerokColors.primaryDark,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 관광지 목록·검색·북마크 공통 장소 행. 담으면 순번을, 아니면 「+」를 보여 준다.
class _PlacePickerTile extends StatelessWidget {
  const _PlacePickerTile({
    required this.place,
    required this.selectedOrder,
    required this.onTap,
  });

  final ExplorePlace place;
  final int? selectedOrder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final order = selectedOrder;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(ChaerokRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: order != null ? ChaerokColors.primaryDark : null,
                border: order != null
                    ? null
                    : Border.all(color: ChaerokColors.border, width: 1.5),
              ),
              child: order != null
                  ? Text(
                      '$order',
                      style: ChaerokTypography.caption.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : const Icon(
                      Icons.add,
                      size: 16,
                      color: ChaerokColors.textSecondary,
                    ),
            ),
            const SizedBox(width: ChaerokSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          place.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ChaerokTypography.bodyMedium.copyWith(
                            fontWeight: order != null
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (place.isHeritageModeEligible) ...[
                        const SizedBox(width: ChaerokSpacing.xs),
                        const ChaerokHeritageBadge(),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    place.categoryDisplayLabel,
                    style: ChaerokTypography.caption.copyWith(
                      color: ChaerokColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 확정 버튼 위 「담은 장소」 한 줄 칩. 길게 눌러 끌면 순서가 바뀌고, 칩을
/// 누르면 지도에서 그 장소를 강조하며, ×로 뺀다. 남은 자리는 점선 칩으로 보여 준다.
class _SelectedPlacesTray extends StatelessWidget {
  const _SelectedPlacesTray({
    required this.places,
    required this.maxCount,
    required this.focusedOrder,
    required this.onTap,
    required this.onRemove,
    required this.onReorder,
  });

  final List<ExplorePlace> places;
  final int maxCount;
  final int? focusedOrder;
  final ValueChanged<int> onTap;
  final ValueChanged<ExplorePlace> onRemove;
  final ReorderCallback onReorder;

  static const double _height = 34;

  @override
  Widget build(BuildContext context) {
    final remaining = maxCount - places.length;
    final placeholder = _PlaceholderChip(
      label: places.isEmpty
          ? '장소를 담으면 여기에 순서대로 보여요 (최대 $maxCount곳)'
          : '+ $remaining곳 더',
    );
    if (places.isEmpty) {
      return SizedBox(
        height: _height,
        child: Align(alignment: Alignment.centerLeft, child: placeholder),
      );
    }
    return SizedBox(
      height: _height,
      child: ReorderableListView.builder(
        scrollDirection: Axis.horizontal,
        buildDefaultDragHandles: false,
        itemCount: places.length,
        onReorder: onReorder,
        footer: remaining > 0
            ? Padding(
                padding: const EdgeInsets.only(left: 6),
                child: placeholder,
              )
            : null,
        proxyDecorator: (child, index, animation) =>
            Material(color: Colors.transparent, elevation: 4, child: child),
        itemBuilder: (context, index) {
          final place = places[index];
          return ReorderableDelayedDragStartListener(
            key: ValueKey(place.identityKey),
            index: index,
            child: Padding(
              padding: EdgeInsets.only(left: index == 0 ? 0 : 6),
              child: _SelectedPlaceChip(
                order: index + 1,
                title: place.title,
                isFocused: focusedOrder == index + 1,
                onTap: () => onTap(index + 1),
                onRemove: () => onRemove(place),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SelectedPlaceChip extends StatelessWidget {
  const _SelectedPlaceChip({
    required this.order,
    required this.title,
    required this.isFocused,
    required this.onTap,
    required this.onRemove,
  });

  final int order;
  final String title;
  final bool isFocused;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ChaerokColors.sageLight,
      shape: StadiumBorder(
        side: BorderSide(
          color: isFocused ? ChaerokColors.primaryDark : Colors.transparent,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.only(left: 6),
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
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ChaerokTypography.caption.copyWith(
                    color: ChaerokColors.primaryDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: '빼기',
                onPressed: onRemove,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: const Icon(
                  Icons.close,
                  size: 14,
                  color: ChaerokColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaceholderChip extends StatelessWidget {
  const _PlaceholderChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(ChaerokRadius.full),
        border: Border.all(color: ChaerokColors.primary),
      ),
      child: Text(
        label,
        style: ChaerokTypography.caption.copyWith(
          color: ChaerokColors.textSecondary,
        ),
      ),
    );
  }
}
