import 'package:chaerok/features/film_roll/domain/entity/film_roll_place.dart';
import 'package:chaerok/features/film_roll/domain/repository/film_roll_place_repository.dart';
import 'package:chaerok/features/film_roll/domain/usecase/backfill_place_heritage_use_case.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubFilmRollPlaceRepository implements FilmRollPlaceRepository {
  _StubFilmRollPlaceRepository(this.places);

  final List<FilmRollPlace> places;
  final List<String> markedHeritage = [];
  bool failMark = false;

  @override
  Future<List<FilmRollPlace>> findByFilmRoll(String filmRollId) async => places;

  @override
  Future<void> markHeritage(String filmRollPlaceId) async {
    if (failMark) throw Exception('로컬 저장 실패');
    markedHeritage.add(filmRollPlaceId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

FilmRollPlace _place(String id, {int? serverPlaceId, bool heritage = false}) =>
    FilmRollPlace(
      id: id,
      filmRollId: 'fr-1',
      name: id,
      address: '충남',
      category: 'TOURISM',
      latitude: 36.5,
      longitude: 127.1,
      visitOrder: 0,
      isVisited: false,
      photoCount: 0,
      serverPlaceId: serverPlaceId,
      heritage: heritage,
    );

void main() {
  test('서버 장소 중 아직 유적지로 표시되지 않은 곳만 Heritage API로 확인한다', () async {
    final repository = _StubFilmRollPlaceRepository([
      _place('gongsan', serverPlaceId: 1),
      _place('cafe', serverPlaceId: 2),
      _place('kakao'), // 서버 ID 없음 → 조회 불가
      _place('known', serverPlaceId: 3, heritage: true), // 이미 유적지
    ]);
    final asked = <int>[];

    final changed = await BackfillPlaceHeritageUseCase(
      repository,
      isHeritage: (placeId) async {
        asked.add(placeId);
        return placeId == 1;
      },
      checkedPlaceIds: <int>{},
    ).call('fr-1');

    expect(asked..sort(), [1, 2]);
    expect(repository.markedHeritage, ['gongsan']);
    expect(changed, isTrue);
  });

  test('이미 확인한 장소는 다시 조회하지 않는다', () async {
    final repository = _StubFilmRollPlaceRepository([
      _place('cafe', serverPlaceId: 2),
    ]);
    final checked = <int>{};
    var calls = 0;
    final useCase = BackfillPlaceHeritageUseCase(
      repository,
      isHeritage: (_) async {
        calls++;
        return false;
      },
      checkedPlaceIds: checked,
    );

    await useCase.call('fr-1');
    final changed = await useCase.call('fr-1');

    expect(calls, 1);
    expect(changed, isFalse);
  });

  test('조회에 실패한 장소는 건너뛰고 다음 기회에 다시 확인한다', () async {
    final repository = _StubFilmRollPlaceRepository([
      _place('gongsan', serverPlaceId: 1),
    ]);
    final checked = <int>{};
    var fail = true;
    final useCase = BackfillPlaceHeritageUseCase(
      repository,
      isHeritage: (_) async {
        if (fail) throw Exception('네트워크 오류');
        return true;
      },
      checkedPlaceIds: checked,
    );

    expect(await useCase.call('fr-1'), isFalse);
    expect(repository.markedHeritage, isEmpty);

    fail = false;
    expect(await useCase.call('fr-1'), isTrue);
    expect(repository.markedHeritage, ['gongsan']);
  });

  test('같은 서버 장소가 다른 필름롤에 있어도 각 행을 유적지로 표시한다', () async {
    final checked = <int>{};
    final first = _StubFilmRollPlaceRepository([
      _place('gongsan-1', serverPlaceId: 1),
    ]);
    final second = _StubFilmRollPlaceRepository([
      _place('gongsan-2', serverPlaceId: 1),
    ]);
    Future<bool> isHeritage(int _) async => true;

    await BackfillPlaceHeritageUseCase(
      first,
      isHeritage: isHeritage,
      checkedPlaceIds: checked,
    ).call('fr-1');
    final changed = await BackfillPlaceHeritageUseCase(
      second,
      isHeritage: isHeritage,
      checkedPlaceIds: checked,
    ).call('fr-2');

    expect(first.markedHeritage, ['gongsan-1']);
    expect(second.markedHeritage, ['gongsan-2']);
    expect(changed, isTrue);
  });

  test('로컬 저장에 실패하면 다음 기회에 다시 확인한다', () async {
    final repository = _StubFilmRollPlaceRepository([
      _place('gongsan', serverPlaceId: 1),
    ])..failMark = true;
    var calls = 0;
    final useCase = BackfillPlaceHeritageUseCase(
      repository,
      isHeritage: (_) async {
        calls++;
        return true;
      },
      checkedPlaceIds: <int>{},
    );

    expect(await useCase.call('fr-1'), isFalse);

    repository.failMark = false;
    expect(await useCase.call('fr-1'), isTrue);
    expect(calls, 2);
    expect(repository.markedHeritage, ['gongsan']);
  });
}
