import 'dart:async';

import 'package:chaerok/data/models/api_error.dart';
import 'package:chaerok/data/models/heritage_place_response.dart';
import 'package:chaerok/data/models/odii_place_guide_response.dart';
import 'package:chaerok/features/heritage/domain/entity/heritage_guide.dart';
import 'package:chaerok/features/heritage/domain/usecase/load_heritage_guide_use_case.dart';
import 'package:flutter_test/flutter_test.dart';

HeritagePlaceResponse _heritage({bool heritage = true, String? overview}) =>
    HeritagePlaceResponse(
      placeId: 1,
      title: '공주 공산성',
      heritage: heritage,
      regionName: '공주시',
      address: '충남 공주시 웅진로 280',
      overview: overview ?? '<p>백제 웅진 시대의<br>왕성</p>',
      imageUrl: 'https://example.com/gongsan.jpg',
    );

OdiiPlaceGuideResponse _odii({
  bool audio = false,
  String audioUrl = 'https://example.com/a.mp3',
  String? script,
  String? fallback,
}) => OdiiPlaceGuideResponse(
  placeId: 1,
  placeTitle: '공주 공산성',
  heritage: true,
  audioAvailable: audio,
  audioGuide: audio
      ? OdiiAudioGuideResponse(
          storyId: 's1',
          title: '공주 공산성',
          audioTitle: '공산성, 웅진 백제의 시간',
          playTime: const Duration(seconds: 272),
          audioUrl: audioUrl,
        )
      : null,
  guideScript: script,
  fallbackOverview: fallback,
);

void main() {
  var odiiCalls = 0;

  LoadHeritageGuideUseCase useCase({
    required Future<HeritagePlaceResponse> Function() heritage,
    Future<OdiiPlaceGuideResponse> Function()? odii,
    Duration heritageTimeout = const Duration(seconds: 10),
    Duration odiiTimeout = const Duration(seconds: 12),
  }) {
    odiiCalls = 0;
    return LoadHeritageGuideUseCase(
      fetchHeritagePlace: (_) => heritage(),
      fetchOdiiGuide: (_) {
        odiiCalls++;
        return (odii ?? () async => _odii())();
      },
      heritageTimeout: heritageTimeout,
      odiiTimeout: odiiTimeout,
    );
  }

  test('heritage=false면 Odii를 부르지 않고 유적지 아님을 반환한다 (Case 4)', () async {
    final result = await useCase(
      heritage: () async => _heritage(heritage: false),
    ).call(1);

    expect(result, isA<NotHeritageGuide>());
    expect(odiiCalls, 0);
  });

  test('PLACE_NOT_FOUND·HERITAGE_001 등 Heritage 조회 실패는 유적지 아님으로 본다', () async {
    final result = await useCase(
      heritage: () async => throw const ApiError(
        statusCode: 400,
        message: 'TourAPI 콘텐츠가 없습니다.',
        errorCode: 'HERITAGE_001',
      ),
    ).call(1);

    expect(result, isA<NotHeritageGuide>());
    expect(odiiCalls, 0);
  });

  test('Heritage 응답이 시간 안에 오지 않으면 유적지 아님으로 본다', () async {
    final result = await useCase(
      heritage: () => Completer<HeritagePlaceResponse>().future,
      heritageTimeout: const Duration(milliseconds: 10),
    ).call(1);

    expect(result, isA<NotHeritageGuide>());
  });

  test('Case 1 — 재생 가능한 오디오가 있으면 오디오와 정리된 대본을 담는다', () async {
    final result = await useCase(
      heritage: () async => _heritage(),
      odii: () async => _odii(audio: true, script: '<p>백제는<br>475년</p>'),
    ).call(1);

    final guide = result as HeritageGuide;
    expect(guide.placeId, 1);
    expect(guide.title, '공주 공산성');
    expect(guide.historyOverview, '백제 웅진 시대의\n왕성');
    expect(guide.imageUrl, 'https://example.com/gongsan.jpg');
    final content = guide.content as HeritageAudioContent;
    expect(content.audio.audioTitle, '공산성, 웅진 백제의 시간');
    expect(content.audio.playTime, const Duration(seconds: 272));
    expect(content.script, '백제는\n475년');
  });

  test('audioAvailable이어도 URL이 비어 있으면 대본 기준으로 판단한다', () async {
    final result = await useCase(
      heritage: () async => _heritage(),
      odii: () async => _odii(audio: true, audioUrl: '', script: '해설'),
    ).call(1);

    expect((result as HeritageGuide).content, isA<HeritageScriptContent>());
  });

  test('Case 2 — 대본만 있으면 대본 콘텐츠를 반환한다', () async {
    final result = await useCase(
      heritage: () async => _heritage(),
      odii: () async => _odii(script: '해미읍성은&nbsp;조선의 읍성'),
    ).call(1);

    final content = (result as HeritageGuide).content as HeritageScriptContent;
    expect(content.script, '해미읍성은 조선의 읍성');
  });

  test('Case 3 — 대본도 없으면 정리된 소개 문구를 반환한다', () async {
    final result = await useCase(
      heritage: () async => _heritage(),
      odii: () async => _odii(fallback: '<p>예산의 오래된 사찰</p>'),
    ).call(1);

    final content =
        (result as HeritageGuide).content as HeritageOverviewContent;
    expect(content.overview, '예산의 오래된 사찰');
  });

  test('Odii 조회가 실패하면 Heritage 정보는 유지하고 Case 3으로 처리한다', () async {
    final result = await useCase(
      heritage: () async => _heritage(),
      odii: () async => throw const ApiError(statusCode: 500, message: '오류'),
    ).call(1);

    final guide = result as HeritageGuide;
    expect(guide.historyOverview, '백제 웅진 시대의\n왕성');
    expect(guide.content, isA<HeritageOverviewContent>());
    expect((guide.content as HeritageOverviewContent).overview, isNull);
  });

  test('Odii 응답이 시간 안에 오지 않으면 Case 3으로 처리한다', () async {
    final result = await useCase(
      heritage: () async => _heritage(),
      odii: () => Completer<OdiiPlaceGuideResponse>().future,
      odiiTimeout: const Duration(milliseconds: 10),
    ).call(1);

    expect((result as HeritageGuide).content, isA<HeritageOverviewContent>());
  });

  test('Heritage overview가 비어 있으면 historyOverview는 null이다', () async {
    final result = await useCase(
      heritage: () async => _heritage(overview: '  '),
      odii: () async => _odii(),
    ).call(1);

    expect((result as HeritageGuide).historyOverview, isNull);
  });

  test('기본 타임아웃은 Heritage 10초, Odii 12초다 (서버 Odii 처리 제한 9초 + 네트워크 여유)', () {
    const useCase = LoadHeritageGuideUseCase();

    expect(useCase.heritageTimeout, const Duration(seconds: 10));
    expect(useCase.odiiTimeout, const Duration(seconds: 12));
  });
}
