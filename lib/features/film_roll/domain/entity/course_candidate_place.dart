import 'package:chaerok/data/models/course_place_response.dart';
import 'package:chaerok/features/explore/domain/explore_place.dart';
import 'package:chaerok/features/film_roll/domain/repository/film_roll_exceptions.dart';

/// 추천/커스텀 코스 후보에 포함된 장소 하나를 필름롤 스냅샷으로 저장하기 위한 입력 값.
/// [CoursesApi.getRecommendedCourses]가 반환하는 [CoursePlaceResponse]나 커스텀 코스
/// 피커의 [ExplorePlace]를 그대로 저장하지 않고 이 값 객체로 변환한 뒤 코스 확정
/// 시점에만 로컬 DB에 저장한다.
class CourseCandidatePlace {
  const CourseCandidatePlace({
    required this.name,
    required this.address,
    required this.category,
    required this.latitude,
    required this.longitude,
    required this.visitOrder,
    this.serverPlaceId,
    this.externalPlaceId,
    this.imageUrl,
    this.heritage = false,
  });

  /// 좌표(위도/경도)가 없으면 [InvalidCoursePlaceException]을 던진다
  /// ([SelectCourseUseCase]가 이 값을 저장하기 전에 호출됨).
  factory CourseCandidatePlace.fromCoursePlaceResponse(
    CoursePlaceResponse response, {
    required int visitOrder,
  }) {
    final latitude = response.latitude;
    final longitude = response.longitude;
    if (latitude == null || longitude == null) {
      throw InvalidCoursePlaceException(response.title, '좌표 정보 없음');
    }
    _validateCoordinateRange(response.title, latitude, longitude);

    return CourseCandidatePlace(
      serverPlaceId: response.placeId,
      externalPlaceId: response.externalPlaceId,
      name: response.title,
      address: response.address,
      category: response.categoryDetail ?? response.categoryGroup,
      latitude: latitude,
      longitude: longitude,
      visitOrder: visitOrder,
      heritage: response.heritage,
    );
  }

  /// 커스텀 코스 피커(관광지 목록·검색·북마크 통합 모델 [ExplorePlace])에서
  /// 사용자가 고른 장소를 필름롤 스냅샷 입력으로 변환한다. [ExplorePlace]는
  /// 좌표가 항상 있지만(비-nullable), NaN/범위 밖 값은 여전히 방어한다.
  ///
  /// [resolvedServerPlaceId]가 있으면 [place.serverId] 대신 그 값을 쓴다.
  /// 카카오 장소는 코스 생성 요청 *전*엔 [place.serverId]가 항상 null인데,
  /// `POST /api/courses`가 그 자리에서 장소를 찾거나 만들어 실제 서버
  /// placeId를 응답에 담아 돌려준다([SelectCustomCourseUseCase] 참고). 이걸
  /// 무시하고 [place.serverId](null)를 그대로 쓰면, 서버엔 place row가 이미
  /// 있는데 로컬 `serverPlaceId`만 영원히 null로 남아 방문 인증이 서버에
  /// 동기화되지 않는다.
  ///
  /// [resolvedHeritage]는 코스 생성 응답의 유적지 여부다. 응답에 아직 값이
  /// 없을 수 있어 목록·검색에서 받은 [ExplorePlace.heritage]와 합쳐 판단한다.
  factory CourseCandidatePlace.fromExplorePlace(
    ExplorePlace place, {
    required int visitOrder,
    int? resolvedServerPlaceId,
    bool resolvedHeritage = false,
  }) {
    _validateCoordinateRange(place.title, place.latitude, place.longitude);

    return CourseCandidatePlace(
      serverPlaceId: resolvedServerPlaceId ?? place.serverId,
      externalPlaceId: place.externalPlaceId,
      name: place.title,
      address: place.address,
      category: place.categoryDetailLabel.isNotEmpty
          ? place.categoryDetailLabel
          : place.categoryGroupWire,
      latitude: place.latitude,
      longitude: place.longitude,
      visitOrder: visitOrder,
      imageUrl: place.imageUrl,
      heritage: resolvedHeritage || place.heritage,
    );
  }

  /// 좌표(위도/경도)가 유한하지 않거나 유효 범위를 벗어나면
  /// [InvalidCoursePlaceException]을 던진다. 0으로 대체해 저장하면 실제
  /// 좌표(기니만)로 오인될 수 있고, NaN/Infinity나 범위를 벗어난 값도 지도
  /// 표시·거리 계산을 깨뜨릴 수 있어 코스 확정 자체를 막는다.
  static void _validateCoordinateRange(
    String placeName,
    double latitude,
    double longitude,
  ) {
    if (!latitude.isFinite || !longitude.isFinite) {
      throw InvalidCoursePlaceException(
        placeName,
        'latitude=$latitude, longitude=$longitude (유한한 값이 아님)',
      );
    }
    if (latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      throw InvalidCoursePlaceException(
        placeName,
        'latitude=$latitude, longitude=$longitude (허용 범위 밖: '
        'latitude [-90, 90], longitude [-180, 180])',
      );
    }
  }

  final int? serverPlaceId;
  final String? externalPlaceId;
  final String name;
  final String address;
  final String category;
  final double latitude;
  final double longitude;
  final String? imageUrl;
  final int visitOrder;

  /// 서버가 판정한 유적지 여부.
  final bool heritage;

  /// 추천 코스 응답엔 이미지가 없어 나중에(장소 상세 API로) 보충할 때 쓴다.
  CourseCandidatePlace copyWith({String? imageUrl}) {
    return CourseCandidatePlace(
      serverPlaceId: serverPlaceId,
      externalPlaceId: externalPlaceId,
      name: name,
      address: address,
      category: category,
      latitude: latitude,
      longitude: longitude,
      visitOrder: visitOrder,
      imageUrl: imageUrl ?? this.imageUrl,
      heritage: heritage,
    );
  }
}
