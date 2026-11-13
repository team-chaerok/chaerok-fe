import 'dart:convert';

import 'package:chaerok/data/models/odii_place_guide_response.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Case 1 — 오디오 있음: 대표 오디오와 대본을 파싱한다', () {
    final json =
        jsonDecode('''
    {
      "placeId": 1,
      "placeTitle": "공주 공산성",
      "heritage": true,
      "audioAvailable": true,
      "audioGuide": {
        "storyId": "story-1",
        "title": "공주 공산성",
        "audioTitle": "공산성, 웅진 백제의 시간",
        "playTime": 272,
        "audioUrl": "https://example.com/audio.mp3",
        "imageUrl": "https://example.com/image.jpg"
      },
      "guideScript": "백제는 475년 웅진으로 도읍을 옮깁니다.",
      "fallbackOverview": null
    }
    ''')
            as Map<String, dynamic>;

    final result = OdiiPlaceGuideResponse.fromJson(json);

    expect(result.placeId, 1);
    expect(result.placeTitle, '공주 공산성');
    expect(result.heritage, isTrue);
    expect(result.audioAvailable, isTrue);
    expect(result.guideScript, '백제는 475년 웅진으로 도읍을 옮깁니다.');
    expect(result.fallbackOverview, isNull);

    final guide = result.audioGuide!;
    expect(guide.storyId, 'story-1');
    expect(guide.title, '공주 공산성');
    expect(guide.audioTitle, '공산성, 웅진 백제의 시간');
    expect(guide.playTime, const Duration(seconds: 272));
    expect(guide.audioUrl, 'https://example.com/audio.mp3');
    expect(guide.imageUrl, 'https://example.com/image.jpg');
  });

  test('Case 2 — 대본만 있음: audioGuide는 null, guideScript는 유지한다', () {
    final result = OdiiPlaceGuideResponse.fromJson(const {
      'placeId': 2,
      'placeTitle': '해미읍성',
      'heritage': true,
      'audioAvailable': false,
      'audioGuide': null,
      'guideScript': '해미읍성은 조선 시대의 읍성입니다.',
      'fallbackOverview': null,
    });

    expect(result.audioAvailable, isFalse);
    expect(result.audioGuide, isNull);
    expect(result.guideScript, '해미읍성은 조선 시대의 읍성입니다.');
  });

  test('Case 3 — Odii 없음: 소개 문구만 내려온다', () {
    final result = OdiiPlaceGuideResponse.fromJson(const {
      'placeId': 3,
      'placeTitle': '향천사',
      'heritage': true,
      'audioAvailable': false,
      'audioGuide': null,
      'guideScript': null,
      'fallbackOverview': '예산의 오래된 사찰',
    });

    expect(result.audioGuide, isNull);
    expect(result.guideScript, isNull);
    expect(result.fallbackOverview, '예산의 오래된 사찰');
  });

  test('audioAvailable이 true여도 audioUrl이 비어 있으면 재생할 수 없다', () {
    final result = OdiiPlaceGuideResponse.fromJson(const {
      'placeId': 4,
      'placeTitle': '장소',
      'heritage': true,
      'audioAvailable': true,
      'audioGuide': {
        'storyId': 'story-4',
        'title': '장소',
        'playTime': 10,
        'audioUrl': '',
      },
    });

    expect(result.hasPlayableAudio, isFalse);
  });

  test('대표 오디오와 audioUrl이 있으면 재생할 수 있다', () {
    final result = OdiiPlaceGuideResponse.fromJson(const {
      'placeId': 5,
      'placeTitle': '장소',
      'heritage': true,
      'audioAvailable': true,
      'audioGuide': {
        'storyId': 'story-5',
        'title': '장소',
        'playTime': 10,
        'audioUrl': 'https://example.com/a.mp3',
      },
    });

    expect(result.hasPlayableAudio, isTrue);
  });

  test('공백뿐인 대본과 소개 문구는 없는 것으로 본다', () {
    final result = OdiiPlaceGuideResponse.fromJson(const {
      'placeId': 6,
      'placeTitle': '장소',
      'heritage': true,
      'audioAvailable': false,
      'guideScript': '   ',
      'fallbackOverview': '\n',
    });

    expect(result.guideScript, isNull);
    expect(result.fallbackOverview, isNull);
  });

  test('실제 응답 예시(부여 궁남지)를 파싱한다', () {
    final result = OdiiPlaceGuideResponse.fromJson(const {
      'placeId': 12,
      'placeTitle': '서동공원과 궁남지',
      'heritage': true,
      'audioAvailable': true,
      'audioGuide': {
        'storyId': '5289',
        'title': '부여 궁남지',
        'audioTitle': '부여 궁남지',
        'playTime': 136,
        'audioUrl':
            'https://sfj608538-sfj608538.ktcdn.co.kr/file/audio/56/16118.mp3',
        'imageUrl':
            'https://sfj608538-sfj608538.ktcdn.co.kr/file/image/service/11243.jpg',
      },
      'guideScript': '서동왕자와 선화공주의 이야기.   삼국사기는 궁남지에 대해',
      'fallbackOverview': null,
    });

    expect(result.hasPlayableAudio, isTrue);
    expect(result.audioGuide!.storyId, '5289');
    expect(result.audioGuide!.playTime, const Duration(seconds: 136));
    expect(result.guideScript, isNotNull);
    expect(result.fallbackOverview, isNull);
  });
}
