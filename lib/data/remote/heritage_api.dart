import 'package:chaerok/core/network/dio_client.dart';
import 'package:chaerok/data/models/heritage_place_response.dart';
import 'package:chaerok/data/models/odii_place_guide_response.dart';

/// HeritageApi 클래스는 역사·유적 모드(Heritage)와 Odii 오디오 가이드 API 호출을
/// 제공합니다.
///
/// 두 API 모두 `placeId`(DB에 등록된 TourAPI 장소)로만 조회할 수 있다. 위치 정보는
/// 서버로 보내지 않는다. 장소가 없으면 `PLACE_NOT_FOUND`, TourAPI 콘텐츠 ID가 없는
/// 장소(카카오 단독 등)면 `400 HERITAGE_001` 오류가 난다.
class HeritageApi {
  const HeritageApi._();

  /// [역사 테마 대상 장소 조회] API 호출
  /// TourAPI를 실시간 조회해 유적지 전용 모드 대상 여부와 기본 역사 정보를 조회합니다.
  static Future<HeritagePlaceResponse> getHeritagePlace(int placeId) async {
    final response = await DioClient.instance.get<HeritagePlaceResponse>(
      '/api/heritage/places/$placeId',
      fromJson: (data) =>
          HeritagePlaceResponse.fromJson(data as Map<String, dynamic>),
    );
    return _requireData(response.data, 'heritage');
  }

  /// [유적지 대표 오디오 가이드 조회] API 호출
  /// Heritage 대상이면 Odii를 실시간 조회해 대표 오디오 1개 또는 해설 대본을,
  /// 없으면 TourAPI 소개 문구를 대체 정보로 조회합니다.
  static Future<OdiiPlaceGuideResponse> getOdiiGuide(int placeId) async {
    final response = await DioClient.instance.get<OdiiPlaceGuideResponse>(
      '/api/odii/places/$placeId',
      fromJson: (data) =>
          OdiiPlaceGuideResponse.fromJson(data as Map<String, dynamic>),
    );
    return _requireData(response.data, 'odii');
  }

  /// 두 API 모두 본문이 비면 화면에 쓸 기본값이 없으므로(빈 객체로 대체하면
  /// "유적지 아님"과 구분되지 않는다) 호출부가 실패로 처리하도록 예외를 던진다.
  static T _requireData<T>(T? data, String name) {
    if (data == null) {
      throw FormatException('$name 응답 본문이 비어 있습니다.');
    }
    return data;
  }
}
