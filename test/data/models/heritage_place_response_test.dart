import 'dart:convert';

import 'package:chaerok/data/models/heritage_place_response.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Swagger 예시 응답을 정상 파싱한다', () {
    final json =
        jsonDecode('''
    {
      "placeId": 1,
      "contentId": "126508",
      "title": "공주 공산성",
      "address": "충청남도 공주시 웅진로 280",
      "regionName": "공주시",
      "heritage": true,
      "lclsSystm1": "HS",
      "lclsSystm2": "HS01",
      "lclsSystm3": "HS010100",
      "overview": "백제 웅진 시대의 왕성으로 알려진 산성",
      "imageUrl": "https://example.com/gongsan.jpg"
    }
    ''')
            as Map<String, dynamic>;

    final result = HeritagePlaceResponse.fromJson(json);

    expect(result.placeId, 1);
    expect(result.contentId, '126508');
    expect(result.title, '공주 공산성');
    expect(result.address, '충청남도 공주시 웅진로 280');
    expect(result.regionName, '공주시');
    expect(result.heritage, isTrue);
    expect(result.lclsSystm1, 'HS');
    expect(result.lclsSystm2, 'HS01');
    expect(result.lclsSystm3, 'HS010100');
    expect(result.overview, '백제 웅진 시대의 왕성으로 알려진 산성');
    expect(result.imageUrl, 'https://example.com/gongsan.jpg');
  });

  test('TourAPI 조회 실패로 선택 필드가 비어 와도 null로 처리한다', () {
    final json =
        jsonDecode('''
    {
      "placeId": 2,
      "title": "제민천",
      "heritage": false
    }
    ''')
            as Map<String, dynamic>;

    final result = HeritagePlaceResponse.fromJson(json);

    expect(result.placeId, 2);
    expect(result.title, '제민천');
    expect(result.heritage, isFalse);
    expect(result.contentId, isNull);
    expect(result.address, isNull);
    expect(result.regionName, isNull);
    expect(result.lclsSystm1, isNull);
    expect(result.overview, isNull);
    expect(result.imageUrl, isNull);
  });

  test('heritage 필드가 없으면 유적지가 아닌 것으로 본다', () {
    final result = HeritagePlaceResponse.fromJson(const {
      'placeId': 3,
      'title': '이름만 있는 장소',
    });

    expect(result.heritage, isFalse);
  });
}
