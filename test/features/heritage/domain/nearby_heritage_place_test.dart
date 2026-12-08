import 'package:chaerok/features/film_roll/domain/entity/film_roll_place.dart';
import 'package:chaerok/features/heritage/domain/nearby_heritage_place.dart';
import 'package:flutter_test/flutter_test.dart';

FilmRollPlace _place(
  String id, {
  required double latitude,
  bool heritage = true,
  int? serverPlaceId = 1,
}) => FilmRollPlace(
  id: id,
  filmRollId: 'fr1',
  name: id,
  address: '충남 공주시',
  category: 'TOURISM',
  latitude: latitude,
  longitude: 127.12,
  visitOrder: 0,
  isVisited: false,
  photoCount: 0,
  serverPlaceId: serverPlaceId,
  heritage: heritage,
);

// 위도 0.0001도 ≈ 11m.
const _here = (latitude: 36.4600, longitude: 127.12);

FilmRollPlace? _find(
  List<FilmRollPlace> places, {
  Set<String> dismissed = const {},
  ({double latitude, double longitude})? position = _here,
}) => findNearbyHeritagePlace(
  latitude: position?.latitude,
  longitude: position?.longitude,
  places: places,
  dismissedPlaceIds: dismissed,
);

void main() {
  test('반경 기본값은 방문 인증과 같은 100m다', () {
    expect(kHeritageNearbyRadiusMeters, 100);
  });

  test('반경 안의 유적지를 찾는다', () {
    final near = _place('near', latitude: 36.4605); // 약 55m

    expect(_find([near])?.id, 'near');
  });

  test('반경 밖이면 null이다', () {
    expect(_find([_place('far', latitude: 36.4620)]), isNull); // 약 220m
  });

  test('여러 곳이면 가장 가까운 곳을 고른다', () {
    final places = [
      _place('b', latitude: 36.4608),
      _place('a', latitude: 36.4602),
    ];

    expect(_find(places)?.id, 'a');
  });

  test('유적지 모드 대상이 아니면 제외한다', () {
    expect(
      _find([_place('plain', latitude: 36.4601, heritage: false)]),
      isNull,
    );
    expect(
      _find([_place('noId', latitude: 36.4601, serverPlaceId: null)]),
      isNull,
    );
  });

  test('닫은 장소는 제외하고 다음으로 가까운 곳을 고른다', () {
    final places = [
      _place('a', latitude: 36.4602),
      _place('b', latitude: 36.4608),
    ];

    expect(_find(places, dismissed: {'a'})?.id, 'b');
  });

  test('현재 위치를 모르면 null이다', () {
    expect(_find([_place('a', latitude: 36.46)], position: null), isNull);
  });
}
