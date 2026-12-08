/// `GET /api/heritage/places/{placeId}` 응답.
///
/// 서버가 TourAPI를 실시간 조회해 역사 테마(유적지 전용 모드) 대상 여부와 기본
/// 역사 정보를 돌려준다. 판정 기준은 TourAPI 관광 자원 대분류 `HS`에 예외
/// 정책(궁남지 등)을 더한 것이다. TourAPI 상세 조회가 실패하면 [overview] 등
/// 선택 필드는 null로 올 수 있다.
class HeritagePlaceResponse {
  const HeritagePlaceResponse({
    required this.placeId,
    required this.title,
    required this.heritage,
    this.contentId,
    this.address,
    this.regionName,
    this.lclsSystm1,
    this.lclsSystm2,
    this.lclsSystm3,
    this.overview,
    this.imageUrl,
  });

  factory HeritagePlaceResponse.fromJson(Map<String, dynamic> json) {
    return HeritagePlaceResponse(
      placeId: json['placeId'] as int,
      contentId: json['contentId'] as String?,
      title: json['title'] as String,
      address: json['address'] as String?,
      regionName: json['regionName'] as String?,
      heritage: json['heritage'] as bool? ?? false,
      lclsSystm1: json['lclsSystm1'] as String?,
      lclsSystm2: json['lclsSystm2'] as String?,
      lclsSystm3: json['lclsSystm3'] as String?,
      overview: json['overview'] as String?,
      imageUrl: json['imageUrl'] as String?,
    );
  }

  final int placeId;

  /// TourAPI 콘텐츠 ID.
  final String? contentId;
  final String title;
  final String? address;
  final String? regionName;

  /// 유적지 전용 모드 대상 여부. 필드가 없으면 대상이 아닌 것으로 본다.
  final bool heritage;

  /// TourAPI 관광 자원 분류 코드(대·중·소).
  final String? lclsSystm1;
  final String? lclsSystm2;
  final String? lclsSystm3;

  /// TourAPI 소개 문구. HTML 태그나 줄바꿈이 섞여 올 수 있다.
  final String? overview;
  final String? imageUrl;
}
