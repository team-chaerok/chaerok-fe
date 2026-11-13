import 'package:chaerok/data/models/course_place_response.dart';
import 'package:chaerok/data/models/place_category.dart';
import 'package:chaerok/features/explore/domain/explore_place.dart';
import 'package:chaerok/features/film_roll/domain/entity/course_candidate_place.dart';
import 'package:chaerok/features/film_roll/domain/repository/film_roll_exceptions.dart';
import 'package:flutter_test/flutter_test.dart';

const _base = CoursePlaceResponse(
  source: 'kakao',
  title: '테스트 장소',
  categoryGroup: '카페',
  address: '주소',
);

void main() {
  test('좌표가 있으면 그대로 보존된다', () {
    final place = CourseCandidatePlace.fromCoursePlaceResponse(
      const CoursePlaceResponse(
        source: 'kakao',
        title: '테스트 장소',
        categoryGroup: '카페',
        address: '주소',
        latitude: 37.1,
        longitude: 127.1,
      ),
      visitOrder: 0,
    );

    expect(place.latitude, 37.1);
    expect(place.longitude, 127.1);
  });

  test('좌표가 둘 다 없으면 0으로 대체되지 않고 예외가 발생한다', () {
    expect(
      () => CourseCandidatePlace.fromCoursePlaceResponse(_base, visitOrder: 0),
      throwsA(isA<InvalidCoursePlaceException>()),
    );
  });

  test('longitude만 없어도 예외가 발생한다', () {
    expect(
      () => CourseCandidatePlace.fromCoursePlaceResponse(
        const CoursePlaceResponse(
          source: 'kakao',
          title: '테스트 장소',
          categoryGroup: '카페',
          address: '주소',
          latitude: 37.1,
        ),
        visitOrder: 0,
      ),
      throwsA(isA<InvalidCoursePlaceException>()),
    );
  });

  test('latitude가 NaN이면 예외가 발생한다', () {
    expect(
      () => CourseCandidatePlace.fromCoursePlaceResponse(
        const CoursePlaceResponse(
          source: 'kakao',
          title: '테스트 장소',
          categoryGroup: '카페',
          address: '주소',
          latitude: double.nan,
          longitude: 127.1,
        ),
        visitOrder: 0,
      ),
      throwsA(isA<InvalidCoursePlaceException>()),
    );
  });

  test('longitude가 Infinity이면 예외가 발생한다', () {
    expect(
      () => CourseCandidatePlace.fromCoursePlaceResponse(
        const CoursePlaceResponse(
          source: 'kakao',
          title: '테스트 장소',
          categoryGroup: '카페',
          address: '주소',
          latitude: 37.1,
          longitude: double.infinity,
        ),
        visitOrder: 0,
      ),
      throwsA(isA<InvalidCoursePlaceException>()),
    );
  });

  test('latitude가 90을 초과하면 예외가 발생한다', () {
    expect(
      () => CourseCandidatePlace.fromCoursePlaceResponse(
        const CoursePlaceResponse(
          source: 'kakao',
          title: '테스트 장소',
          categoryGroup: '카페',
          address: '주소',
          latitude: 90.1,
          longitude: 127.1,
        ),
        visitOrder: 0,
      ),
      throwsA(isA<InvalidCoursePlaceException>()),
    );
  });

  test('longitude가 -180 미만이면 예외가 발생한다', () {
    expect(
      () => CourseCandidatePlace.fromCoursePlaceResponse(
        const CoursePlaceResponse(
          source: 'kakao',
          title: '테스트 장소',
          categoryGroup: '카페',
          address: '주소',
          latitude: 37.1,
          longitude: -180.1,
        ),
        visitOrder: 0,
      ),
      throwsA(isA<InvalidCoursePlaceException>()),
    );
  });

  test('fromExplorePlace: ExplorePlace.imageUrl이 그대로 옮겨진다', () {
    const explorePlace = ExplorePlace(
      title: '테스트 장소',
      address: '주소',
      latitude: 37.1,
      longitude: 127.1,
      categoryGroup: PlaceCategoryGroup.tourism,
      categoryGroupWire: 'TOURISM',
      categoryDetail: PlaceCategoryDetail.heritage,
      categoryDetailLabel: '역사',
      source: 'TOUR_API',
      identityKey: 'key',
      imageUrl: 'https://example.com/photo.jpg',
    );

    final place = CourseCandidatePlace.fromExplorePlace(
      explorePlace,
      visitOrder: 0,
    );

    expect(place.imageUrl, 'https://example.com/photo.jpg');
  });

  test(
    'fromExplorePlace: resolvedServerPlaceId가 있으면 ExplorePlace.serverId 대신 그 값을 쓴다',
    () {
      const explorePlace = ExplorePlace(
        title: '카카오 장소',
        address: '주소',
        latitude: 37.1,
        longitude: 127.1,
        categoryGroup: PlaceCategoryGroup.cafeDessert,
        categoryGroupWire: 'CAFE_DESSERT',
        categoryDetail: PlaceCategoryDetail.cafe,
        categoryDetailLabel: '카페',
        source: 'KAKAO_LOCAL',
        identityKey: 'key',
        // 코스 생성 요청 전 카카오 장소는 서버 ID가 항상 없다.
        serverId: null,
        externalPlaceId: 'kakao-1',
      );

      final place = CourseCandidatePlace.fromExplorePlace(
        explorePlace,
        visitOrder: 0,
        resolvedServerPlaceId: 42,
      );

      expect(place.serverPlaceId, 42);
    },
  );

  test(
    'fromExplorePlace: resolvedServerPlaceId가 없으면 ExplorePlace.serverId를 그대로 쓴다',
    () {
      const explorePlace = ExplorePlace(
        title: '테스트 장소',
        address: '주소',
        latitude: 37.1,
        longitude: 127.1,
        categoryGroup: PlaceCategoryGroup.tourism,
        categoryGroupWire: 'TOURISM',
        categoryDetail: PlaceCategoryDetail.heritage,
        categoryDetailLabel: '역사',
        source: 'TOUR_API',
        identityKey: 'key',
        serverId: 7,
      );

      final place = CourseCandidatePlace.fromExplorePlace(
        explorePlace,
        visitOrder: 0,
      );

      expect(place.serverPlaceId, 7);
    },
  );

  test('경계값(latitude 90, longitude 180)은 유효한 좌표로 보존된다', () {
    final place = CourseCandidatePlace.fromCoursePlaceResponse(
      const CoursePlaceResponse(
        source: 'kakao',
        title: '테스트 장소',
        categoryGroup: '카페',
        address: '주소',
        latitude: 90,
        longitude: 180,
      ),
      visitOrder: 0,
    );

    expect(place.latitude, 90);
    expect(place.longitude, 180);
  });

  group('heritage', () {
    const heritageExplorePlace = ExplorePlace(
      title: '공주 공산성',
      address: '주소',
      latitude: 36.46,
      longitude: 127.12,
      categoryGroup: PlaceCategoryGroup.tourism,
      categoryGroupWire: 'TOURISM',
      categoryDetail: PlaceCategoryDetail.heritage,
      categoryDetailLabel: '역사',
      source: 'TOUR_API',
      identityKey: 'key',
      serverId: 1,
      externalPlaceId: '126508',
      heritage: true,
    );

    test('fromCoursePlaceResponse: 응답의 heritage 값을 그대로 옮긴다', () {
      final place = CourseCandidatePlace.fromCoursePlaceResponse(
        const CoursePlaceResponse(
          source: 'TOUR_API',
          title: '공주 공산성',
          categoryGroup: 'TOURISM',
          address: '주소',
          latitude: 36.46,
          longitude: 127.12,
          heritage: true,
        ),
        visitOrder: 0,
      );

      expect(place.heritage, isTrue);
    });

    test('fromCoursePlaceResponse: heritage가 없으면 false다', () {
      final place = CourseCandidatePlace.fromCoursePlaceResponse(
        const CoursePlaceResponse(
          source: 'kakao',
          title: '카페',
          categoryGroup: '카페',
          address: '주소',
          latitude: 36,
          longitude: 127,
        ),
        visitOrder: 0,
      );

      expect(place.heritage, isFalse);
    });

    test('fromExplorePlace: ExplorePlace.heritage를 옮긴다', () {
      final place = CourseCandidatePlace.fromExplorePlace(
        heritageExplorePlace,
        visitOrder: 0,
      );

      expect(place.heritage, isTrue);
    });

    test('fromExplorePlace: 코스 응답이 heritage=true면 그 값을 쓴다', () {
      const explorePlace = ExplorePlace(
        title: '공주 공산성',
        address: '주소',
        latitude: 36.46,
        longitude: 127.12,
        categoryGroup: PlaceCategoryGroup.tourism,
        categoryGroupWire: 'TOURISM',
        categoryDetail: PlaceCategoryDetail.heritage,
        categoryDetailLabel: '역사',
        source: 'TOUR_API',
        identityKey: 'key',
      );

      final place = CourseCandidatePlace.fromExplorePlace(
        explorePlace,
        visitOrder: 0,
        resolvedHeritage: true,
      );

      expect(place.heritage, isTrue);
    });

    test('copyWith는 heritage를 유지한다', () {
      final place = CourseCandidatePlace.fromExplorePlace(
        heritageExplorePlace,
        visitOrder: 0,
      ).copyWith(imageUrl: 'https://example.com/a.jpg');

      expect(place.heritage, isTrue);
    });
  });
}
