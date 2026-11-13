import 'package:chaerok/features/film_roll/domain/entity/film_roll_place.dart';
import 'package:flutter_test/flutter_test.dart';

FilmRollPlace _place({int? serverPlaceId, bool heritage = false}) =>
    FilmRollPlace(
      id: 'p1',
      filmRollId: 'fr1',
      name: '공주 공산성',
      address: '충남 공주시',
      category: '역사',
      latitude: 36.46,
      longitude: 127.12,
      visitOrder: 0,
      isVisited: false,
      photoCount: 0,
      serverPlaceId: serverPlaceId,
      heritage: heritage,
    );

void main() {
  group('FilmRollPlace.isHeritageModeEligible', () {
    test('서버 장소이고 heritage=true면 유적지 모드 대상이다', () {
      expect(
        _place(serverPlaceId: 1, heritage: true).isHeritageModeEligible,
        isTrue,
      );
    });

    test('heritage=false면 대상이 아니다', () {
      expect(_place(serverPlaceId: 1).isHeritageModeEligible, isFalse);
    });

    test('서버 placeId가 없으면 Heritage API를 부를 수 없어 대상이 아니다', () {
      expect(_place(heritage: true).isHeritageModeEligible, isFalse);
    });
  });
}
