import 'package:chaerok/data/models/odii_place_guide_response.dart';

/// 장소 상세 시트의 역사 영역에 보여 줄 조회 결과.
///
/// - [NotHeritageGuide]: 유적지가 아니거나(Case 4) Heritage 조회에 실패해
///   역사 영역을 숨기고 일반 상세만 보여 준다.
/// - [HeritageGuide]: 유적지. Odii 결과에 따라 [HeritageGuide.content]가
///   Case 1~3 중 하나다.
sealed class HeritageGuideResult {
  const HeritageGuideResult();
}

final class NotHeritageGuide extends HeritageGuideResult {
  const NotHeritageGuide();
}

final class HeritageGuide extends HeritageGuideResult {
  const HeritageGuide({
    required this.placeId,
    required this.title,
    required this.content,
    this.historyOverview,
    this.imageUrl,
    this.regionName,
    this.address,
  });

  final int placeId;
  final String title;

  /// 「역사 이야기」에 보여 줄 Heritage API 소개 문구(HTML 정리됨).
  final String? historyOverview;
  final String? imageUrl;
  final String? regionName;
  final String? address;

  /// Odii 카드에 보여 줄 내용.
  final HeritageGuideContent content;
}

/// Odii 카드 내용. 백엔드 응답 Case 1~3에 대응한다.
sealed class HeritageGuideContent {
  const HeritageGuideContent();
}

/// Case 1 — 재생할 수 있는 대표 오디오가 있음. [script]가 있으면
/// 「해설 글로 읽기」도 보여 준다.
///
/// [audio]의 `audioUrl`은 만료 여부가 확인되지 않아 저장하지 않고, 재생할
/// 때마다 이 조회로 새로 받은 값을 쓴다.
final class HeritageAudioContent extends HeritageGuideContent {
  const HeritageAudioContent({required this.audio, this.script});

  final OdiiAudioGuideResponse audio;
  final String? script;
}

/// Case 2 — 오디오 없이 해설 대본만 있음.
final class HeritageScriptContent extends HeritageGuideContent {
  const HeritageScriptContent({required this.script});

  final String script;
}

/// Case 3 — Odii 콘텐츠가 없거나 Odii 조회가 실패·지연됨. 서버가 준 소개
/// 문구([overview])만 보여 주며, 그마저 없으면 null이다.
final class HeritageOverviewContent extends HeritageGuideContent {
  const HeritageOverviewContent({this.overview});

  final String? overview;
}
