import 'dart:async';
import 'dart:developer';

import 'package:chaerok/data/models/heritage_place_response.dart';
import 'package:chaerok/data/models/odii_place_guide_response.dart';
import 'package:chaerok/data/remote/heritage_api.dart';
import 'package:chaerok/features/heritage/domain/entity/heritage_guide.dart';
import 'package:chaerok/features/heritage/domain/heritage_text.dart';

const _tag = 'LoadHeritageGuideUseCase';

/// 장소 상세 시트의 역사 영역 데이터를 조회한다.
///
/// 1. Heritage API로 유적지 여부와 기본 역사 정보를 조회한다. 실패하거나
///    (`PLACE_NOT_FOUND`, `400 HERITAGE_001`, 네트워크 오류, [heritageTimeout] 초과)
///    `heritage=false`면 [NotHeritageGuide]를 반환해 일반 상세를 유지한다.
/// 2. 유적지일 때만 Odii API를 조회해 Case 1~3을 판정한다. Odii 조회가
///    실패하거나 [odiiTimeout] 안에 끝나지 않으면 Heritage 정보는 유지한 채
///    Case 3([HeritageOverviewContent])으로 처리한다.
///
/// 타임아웃은 두 요청을 합친 시간이 아니라 요청마다 따로 적용한다.
/// - Heritage(기본 10초): 서버가 TourAPI 상세 조회에 5초 제한을 두고, 실패하면
///   DB 정보로 대신 응답한다.
/// - Odii(기본 12초): 서버가 Odii 조회 전체(재시도 포함)를 9초로 제한하고, 넘기면
///   200 + `fallbackOverview`로 응답한다. 네트워크 왕복 여유를 위해 3초를 더 둔다.
class LoadHeritageGuideUseCase {
  const LoadHeritageGuideUseCase({
    this.fetchHeritagePlace = HeritageApi.getHeritagePlace,
    this.fetchOdiiGuide = HeritageApi.getOdiiGuide,
    this.heritageTimeout = const Duration(seconds: 10),
    this.odiiTimeout = const Duration(seconds: 12),
  });

  /// 테스트에서 네트워크 호출 없이 주입할 수 있도록 seam으로 뺐다.
  final Future<HeritagePlaceResponse> Function(int placeId) fetchHeritagePlace;
  final Future<OdiiPlaceGuideResponse> Function(int placeId) fetchOdiiGuide;
  final Duration heritageTimeout;
  final Duration odiiTimeout;

  Future<HeritageGuideResult> call(int placeId) async {
    final HeritagePlaceResponse heritage;
    try {
      heritage = await fetchHeritagePlace(placeId).timeout(heritageTimeout);
    } catch (e, st) {
      log(
        'Heritage 조회 실패(placeId=$placeId)',
        name: _tag,
        error: e,
        stackTrace: st,
      );
      return const NotHeritageGuide();
    }
    if (!heritage.heritage) return const NotHeritageGuide();

    return HeritageGuide(
      placeId: heritage.placeId,
      title: heritage.title,
      historyOverview: cleanHeritageText(heritage.overview),
      imageUrl: heritage.imageUrl,
      regionName: heritage.regionName,
      address: heritage.address,
      content: await _loadContent(placeId),
    );
  }

  Future<HeritageGuideContent> _loadContent(int placeId) async {
    final OdiiPlaceGuideResponse odii;
    try {
      odii = await fetchOdiiGuide(placeId).timeout(odiiTimeout);
    } catch (e, st) {
      log('Odii 조회 실패(placeId=$placeId)', name: _tag, error: e, stackTrace: st);
      return const HeritageOverviewContent();
    }

    final script = cleanHeritageText(odii.guideScript);
    final audio = odii.audioGuide;
    if (odii.hasPlayableAudio && audio != null) {
      return HeritageAudioContent(audio: audio, script: script);
    }
    if (script != null) return HeritageScriptContent(script: script);
    return HeritageOverviewContent(
      overview: cleanHeritageText(odii.fallbackOverview),
    );
  }
}
