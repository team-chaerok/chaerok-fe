import 'package:chaerok/data/models/selected_course_place_response.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _json({bool? heritage}) => {
  'placeId': 10,
  'source': 'TOUR_API',
  'title': '공주 공산성',
  'categoryGroup': 'TOURISM',
  'categoryDetail': 'HERITAGE',
  'address': '충청남도 공주시',
  'sequence': 1,
  if (heritage != null) 'heritage': heritage,
};

void main() {
  test('heritage=true를 파싱한다', () {
    final result = SelectedCoursePlaceResponse.fromJson(_json(heritage: true));

    expect(result.heritage, isTrue);
  });

  test('백엔드 반영 전처럼 heritage가 없으면 false로 본다', () {
    final result = SelectedCoursePlaceResponse.fromJson(_json());

    expect(result.heritage, isFalse);
  });
}
