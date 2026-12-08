import 'package:chaerok/data/models/course_place_response.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, dynamic> json({Object? heritage = _absent}) => {
    'placeId': 1,
    'source': 'TOUR_API',
    'title': '공주 공산성',
    'categoryGroup': 'TOURISM',
    'address': '충남 공주시',
    if (!identical(heritage, _absent)) 'heritage': heritage,
  };

  test('heritage 필드를 파싱한다', () {
    expect(CoursePlaceResponse.fromJson(json(heritage: true)).heritage, isTrue);
  });

  test('heritage 필드가 없거나 null이면 false다', () {
    expect(CoursePlaceResponse.fromJson(json()).heritage, isFalse);
    expect(
      CoursePlaceResponse.fromJson(json(heritage: null)).heritage,
      isFalse,
    );
  });

  group('copyWithPlaceId', () {
    const kakaoPlace = CoursePlaceResponse(
      source: 'KAKAO_LOCAL',
      title: '카페',
      categoryGroup: 'CAFE_DESSERT',
      address: '주소',
    );

    test('코스 생성 응답의 heritage=true를 반영한다', () {
      final copied = kakaoPlace.copyWithPlaceId(10, heritage: true);

      expect(copied.placeId, 10);
      expect(copied.heritage, isTrue);
    });

    test('응답 heritage가 false여도 원래 true였으면 유지한다', () {
      final copied = CoursePlaceResponse.fromJson(
        json(heritage: true),
      ).copyWithPlaceId(10);

      expect(copied.heritage, isTrue);
    });
  });
}

const _absent = Object();
