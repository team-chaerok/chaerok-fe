import 'package:chaerok/data/models/place_category.dart';
import 'package:chaerok/features/explore/domain/explore_place.dart';
import 'package:chaerok/features/film_roll/domain/entity/film_roll_place.dart';
import 'package:chaerok/features/home/presentation/widgets/place_detail_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

ExplorePlace _explorePlace({int? serverId, bool heritage = true}) =>
    ExplorePlace(
      title: '공주 공산성',
      address: '충남 공주시',
      latitude: 36.46,
      longitude: 127.12,
      categoryGroup: PlaceCategoryGroup.tourism,
      categoryGroupWire: 'TOURISM',
      categoryDetail: PlaceCategoryDetail.heritage,
      categoryDetailLabel: '역사',
      source: 'TOUR_API',
      identityKey: 'place:1',
      serverId: serverId,
      externalPlaceId: '126508',
      heritage: heritage,
    );

FilmRollPlace _filmRollPlace({
  int? serverPlaceId,
  String? externalPlaceId,
  bool heritage = true,
}) => FilmRollPlace(
  id: 'p1',
  filmRollId: 'fr1',
  name: '공주 공산성',
  address: '충남 공주시',
  category: 'TOURISM',
  latitude: 36.46,
  longitude: 127.12,
  visitOrder: 0,
  isVisited: false,
  photoCount: 0,
  serverPlaceId: serverPlaceId,
  externalPlaceId: externalPlaceId,
  heritage: heritage,
);

void main() {
  group('PlaceDetailSheetPlace.isHeritageModeEligible', () {
    test('탐색 장소: 유적지 모드 조건을 그대로 따른다', () {
      expect(
        PlaceDetailSheetPlace.fromExplorePlace(
          _explorePlace(serverId: 1),
        ).isHeritageModeEligible,
        isTrue,
      );
      expect(
        PlaceDetailSheetPlace.fromExplorePlace(
          _explorePlace(),
        ).isHeritageModeEligible,
        isFalse,
      );
    });

    test('필름롤 장소: 유적지 모드 조건을 그대로 따른다', () {
      expect(
        PlaceDetailSheetPlace.fromFilmRollPlace(
          _filmRollPlace(serverPlaceId: 1),
        ).isHeritageModeEligible,
        isTrue,
      );
      expect(
        PlaceDetailSheetPlace.fromFilmRollPlace(
          _filmRollPlace(serverPlaceId: 1, heritage: false),
        ).isHeritageModeEligible,
        isFalse,
      );
    });
  });

  group('PlaceDetailSheetPlace.fromFilmRollPlace 북마크 출처', () {
    test('유적지 장소는 TourAPI 출처와 탐색 모드와 같은 키로 북마크한다', () {
      final place = PlaceDetailSheetPlace.fromFilmRollPlace(
        _filmRollPlace(serverPlaceId: 1, externalPlaceId: '126508'),
      );
      expect(place.bookmarkSource, 'TOUR_API');
      expect(place.identityKey, 'external:TOUR_API:126508');
    });

    test('유적지가 아니면 출처를 모르므로 비워 둔다', () {
      final place = PlaceDetailSheetPlace.fromFilmRollPlace(
        _filmRollPlace(
          serverPlaceId: 1,
          externalPlaceId: '126508',
          heritage: false,
        ),
      );
      expect(place.bookmarkSource, isEmpty);
      expect(place.identityKey, 'place:1');
    });

    test('유적지여도 외부 ID가 없으면 출처를 비워 둔다', () {
      final place = PlaceDetailSheetPlace.fromFilmRollPlace(
        _filmRollPlace(serverPlaceId: 1),
      );
      expect(place.bookmarkSource, isEmpty);
      expect(place.identityKey, 'place:1');
    });
  });
}
