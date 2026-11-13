import 'package:chaerok/data/models/place_category.dart';
import 'package:chaerok/features/explore/domain/explore_category_filter.dart';
import 'package:chaerok/features/explore/domain/explore_place.dart';
import 'package:flutter_test/flutter_test.dart';

ExplorePlace _place({
  bool heritage = false,
  int? serverId = 1,
  String source = 'TOUR_API',
  PlaceCategoryDetail detail = PlaceCategoryDetail.heritage,
  String label = '역사',
}) => ExplorePlace(
  title: '장소',
  address: '충남',
  latitude: 36.4,
  longitude: 127.1,
  categoryGroup: PlaceCategoryGroup.tourism,
  categoryGroupWire: 'TOURISM',
  categoryDetail: detail,
  categoryDetailLabel: label,
  source: source,
  identityKey: 'key',
  serverId: serverId,
  externalPlaceId: '126508',
  heritage: heritage,
);

void main() {
  group('ExploreCategoryFilter.heritage', () {
    const filter = ExploreCategoryFilter.heritage;

    test('서버가 유적지로 판정한 장소만 보여 준다', () {
      expect(filter.matches(_place(heritage: true)), isTrue);
    });

    test('분류가 역사여도 heritage=false면 제외한다', () {
      expect(filter.matches(_place()), isFalse);
    });

    test('유적지 모드 대상이 아니면(placeId 없음) heritage=true여도 제외한다', () {
      expect(filter.matches(_place(heritage: true, serverId: null)), isFalse);
    });
  });
}
