class SelectedCoursePlaceResponse {
  const SelectedCoursePlaceResponse({
    required this.placeId,
    required this.source,
    required this.title,
    required this.categoryGroup,
    required this.address,
    required this.sequence,
    this.categoryDetail,
    this.heritage = false,
  });

  factory SelectedCoursePlaceResponse.fromJson(Map<String, dynamic> json) {
    return SelectedCoursePlaceResponse(
      placeId: json['placeId'] as int,
      source: json['source'] as String,
      title: json['title'] as String,
      categoryGroup: json['categoryGroup'] as String,
      categoryDetail: json['categoryDetail'] as String?,
      address: json['address'] as String,
      sequence: json['sequence'] as int,
      heritage: json['heritage'] as bool? ?? false,
    );
  }

  final int placeId;
  final String source;
  final String title;
  final String categoryGroup;
  final String? categoryDetail;
  final String address;
  final int sequence;

  /// 유적지 전용 모드 대상 여부. 백엔드 반영 전에는 필드가 없어 false로 온다.
  final bool heritage;
}
