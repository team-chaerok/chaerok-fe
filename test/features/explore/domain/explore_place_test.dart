import 'package:chaerok/data/models/place_search_response.dart';
import 'package:chaerok/features/explore/domain/explore_place.dart';
import 'package:flutter_test/flutter_test.dart';

PlaceSearchResponse _searchResponse({
  int? id,
  String? kakaoPlaceId,
  String? tourContentId,
  required String source,
}) {
  return PlaceSearchResponse(
    id: id,
    kakaoPlaceId: kakaoPlaceId,
    tourContentId: tourContentId,
    title: '장소',
    address: '주소',
    latitude: 0,
    longitude: 0,
    categoryGroup: 'TOURISM',
    categoryDetail: 'HERITAGE',
    source: source,
  );
}

void main() {
  group('ExplorePlace.fromSearchResponse externalPlaceId', () {
    test(
      'source가 KAKAO_LOCAL(실제 백엔드 값)이어도 kakaoPlaceId를 externalPlaceId로 인식한다',
      () {
        final place = _searchResponse(
          kakaoPlaceId: 'kakao-1',
          source: 'KAKAO_LOCAL',
        );

        final result = ExplorePlace.fromSearchResponse(place);

        expect(result.externalPlaceId, 'kakao-1');
        expect(result.identityKey, 'external:KAKAO:kakao-1');
      },
    );

    test(
      'source가 KAKAO(Swagger 예시 값)여도 kakaoPlaceId를 externalPlaceId로 인식한다',
      () {
        final place = _searchResponse(kakaoPlaceId: 'kakao-1', source: 'KAKAO');

        final result = ExplorePlace.fromSearchResponse(place);

        expect(result.externalPlaceId, 'kakao-1');
      },
    );

    test('같은 kakaoPlaceId면 source가 KAKAO든 KAKAO_LOCAL이든 identityKey가 같다', () {
      final viaKakao = ExplorePlace.fromSearchResponse(
        _searchResponse(kakaoPlaceId: 'kakao-1', source: 'KAKAO'),
      );
      final viaKakaoLocal = ExplorePlace.fromSearchResponse(
        _searchResponse(kakaoPlaceId: 'kakao-1', source: 'KAKAO_LOCAL'),
      );

      expect(viaKakao.identityKey, viaKakaoLocal.identityKey);
    });

    test('source가 TOUR_API면 tourContentId를 externalPlaceId로 인식한다', () {
      final place = _searchResponse(
        tourContentId: 'tour-1',
        source: 'TOUR_API',
      );

      final result = ExplorePlace.fromSearchResponse(place);

      expect(result.externalPlaceId, 'tour-1');
    });

    test('id가 null이어도(검색 결과는 DB에 저장되지 않음) 예외 없이 변환된다', () {
      final place = _searchResponse(
        tourContentId: 'tour-1',
        source: 'TOUR_API',
      );

      final result = ExplorePlace.fromSearchResponse(place);

      expect(result.serverId, isNull);
    });
  });

  group('ExplorePlace.isHeritageModeEligible', () {
    PlaceSearchResponse search({
      int? id,
      String? tourContentId,
      String? kakaoPlaceId,
      required String source,
      required bool heritage,
    }) {
      return PlaceSearchResponse(
        id: id,
        tourContentId: tourContentId,
        kakaoPlaceId: kakaoPlaceId,
        title: '공주 공산성',
        address: '충청남도 공주시',
        latitude: 0,
        longitude: 0,
        categoryGroup: 'TOURISM',
        categoryDetail: 'HERITAGE',
        source: source,
        heritage: heritage,
      );
    }

    test('placeId가 있는 TourAPI 장소이고 heritage=true면 대상이다', () {
      final place = ExplorePlace.fromSearchResponse(
        search(
          id: 1,
          tourContentId: '126508',
          source: 'TOUR_API',
          heritage: true,
        ),
      );

      expect(place.heritage, isTrue);
      expect(place.isHeritageModeEligible, isTrue);
    });

    test('heritage=true여도 placeId가 없으면(DB 미등록) 대상이 아니다', () {
      final place = ExplorePlace.fromSearchResponse(
        search(tourContentId: '126508', source: 'TOUR_API', heritage: true),
      );

      expect(place.isHeritageModeEligible, isFalse);
    });

    test('카카오 단독 장소는 heritage=true여도 대상이 아니다', () {
      final place = ExplorePlace.fromSearchResponse(
        search(
          id: 2,
          kakaoPlaceId: 'k-1',
          source: 'KAKAO_LOCAL',
          heritage: true,
        ),
      );

      expect(place.isHeritageModeEligible, isFalse);
    });

    test('heritage=false면 대상이 아니다', () {
      final place = ExplorePlace.fromSearchResponse(
        search(id: 3, tourContentId: '1', source: 'TOUR_API', heritage: false),
      );

      expect(place.isHeritageModeEligible, isFalse);
    });
  });
}
