/// `GET /api/odii/places/{placeId}` 응답.
///
/// 서버는 Heritage 대상 여부를 확인한 뒤 Odii를 실시간 조회해 아래 셋 중 한
/// 형태로 내려준다.
/// - 오디오 있음: [audioGuide] 있음 (+ [guideScript])
/// - 대본만 있음: [guideScript]만 있음
/// - Odii 없음·장애 또는 유적지 아님: [fallbackOverview]만 있음(이마저 null 가능)
///
/// Odii 장애도 200 + `audioAvailable=false`로 오므로, 앱에서는 "콘텐츠 없음"과
/// 구분할 수 없다.
class OdiiPlaceGuideResponse {
  const OdiiPlaceGuideResponse({
    required this.placeId,
    required this.placeTitle,
    required this.heritage,
    required this.audioAvailable,
    this.audioGuide,
    this.guideScript,
    this.fallbackOverview,
  });

  factory OdiiPlaceGuideResponse.fromJson(Map<String, dynamic> json) {
    final rawGuide = json['audioGuide'];
    return OdiiPlaceGuideResponse(
      placeId: json['placeId'] as int,
      placeTitle: json['placeTitle'] as String,
      heritage: json['heritage'] as bool? ?? false,
      audioAvailable: json['audioAvailable'] as bool? ?? false,
      audioGuide: rawGuide is Map<String, dynamic>
          ? OdiiAudioGuideResponse.fromJson(rawGuide)
          : null,
      guideScript: _nonBlank(json['guideScript'] as String?),
      fallbackOverview: _nonBlank(json['fallbackOverview'] as String?),
    );
  }

  final int placeId;
  final String placeTitle;
  final bool heritage;
  final bool audioAvailable;

  /// 서버가 고른 대표 오디오 1개. 여러 이야기 중 선택하는 기능은 없다.
  final OdiiAudioGuideResponse? audioGuide;

  /// Odii 해설 대본 원문(HTML·줄바꿈이 섞일 수 있음). 재생 위치 정보는 없다.
  final String? guideScript;

  /// Odii 콘텐츠가 없을 때 내려오는 TourAPI 소개 문구.
  final String? fallbackOverview;

  /// 실제로 재생할 수 있는 오디오가 있는지. 서버가 `audioAvailable=true`를
  /// 주더라도 URL이 비어 있으면 재생 UI를 띄우지 않는다.
  bool get hasPlayableAudio {
    final url = audioGuide?.audioUrl;
    return audioAvailable && url != null && url.trim().isNotEmpty;
  }

  static String? _nonBlank(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return value;
  }
}

/// [OdiiPlaceGuideResponse.audioGuide] 항목.
class OdiiAudioGuideResponse {
  const OdiiAudioGuideResponse({
    required this.storyId,
    required this.title,
    required this.playTime,
    required this.audioUrl,
    this.audioTitle,
    this.imageUrl,
  });

  factory OdiiAudioGuideResponse.fromJson(Map<String, dynamic> json) {
    return OdiiAudioGuideResponse(
      storyId: json['storyId'] as String,
      title: json['title'] as String,
      audioTitle: json['audioTitle'] as String?,
      playTime: Duration(seconds: (json['playTime'] as num?)?.toInt() ?? 0),
      audioUrl: json['audioUrl'] as String? ?? '',
      imageUrl: json['imageUrl'] as String?,
    );
  }

  final String storyId;
  final String title;
  final String? audioTitle;

  /// 재생 시간. 서버는 초 단위 정수로 내려준다.
  final Duration playTime;

  /// 외부 Odii 서비스 URL. 만료 여부가 확인되지 않아 앱에 저장하지 않고
  /// 재생할 때마다 새로 받은 값을 쓴다.
  final String audioUrl;
  final String? imageUrl;
}
