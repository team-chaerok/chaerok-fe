import 'dart:async';
import 'dart:developer';

import 'package:chaerok/data/remote/heritage_api.dart';
import 'package:chaerok/features/film_roll/domain/entity/film_roll_place.dart';
import 'package:chaerok/features/film_roll/domain/repository/film_roll_place_repository.dart';

const _tag = 'BackfillPlaceHeritageUseCase';

/// Heritage API로 장소가 유적지인지 확인한다. 앱 타임아웃은 상세 시트와 같은
/// 10초다.
Future<bool> defaultIsHeritagePlace(int placeId) async {
  final response = await HeritageApi.getHeritagePlace(
    placeId,
  ).timeout(const Duration(seconds: 10));
  return response.heritage;
}

/// 앱 실행 중 유적지가 아니라고 확인한 서버 장소 id. 화면에 들어올 때마다
/// 다시 조회하지 않도록 기억한다. 유적지로 확인된 장소는 로컬 행마다
/// `heritage`가 표시되므로 여기 넣지 않는다(같은 서버 장소가 다른 필름롤에도
/// 있으면 그 행도 표시해야 한다).
final Set<int> _sessionCheckedPlaceIds = <int>{};

/// 코스 장소의 유적지 여부를 소급 보충한다.
///
/// 코스 응답에 `heritage`가 없던 시기에 확정한 필름롤이나, 코스 응답에 아직
/// 값이 반영되지 않은 경우 코스 장소가 모두 유적지가 아닌 것으로 저장된다.
/// 서버 장소(`serverPlaceId` 있음) 중 아직 유적지로 표시되지 않은 곳만
/// Heritage API로 한 번씩 확인해, 유적지면 로컬에 표시한다.
///
/// 조회나 로컬 저장에 실패한 장소는 확인한 것으로 치지 않아 다음 기회에 다시
/// 확인한다.
class BackfillPlaceHeritageUseCase {
  BackfillPlaceHeritageUseCase(
    this._placeRepository, {
    this.isHeritage = defaultIsHeritagePlace,
    Set<int>? checkedPlaceIds,
  }) : _checkedPlaceIds = checkedPlaceIds ?? _sessionCheckedPlaceIds;

  final FilmRollPlaceRepository _placeRepository;

  /// 테스트에서 네트워크 없이 주입할 수 있도록 seam으로 뺐다.
  final Future<bool> Function(int placeId) isHeritage;
  final Set<int> _checkedPlaceIds;

  /// 유적지로 새로 표시한 장소가 있으면 true.
  Future<bool> call(String filmRollId) async {
    final places = await _placeRepository.findByFilmRoll(filmRollId);
    final targets = places.where(
      (place) =>
          !place.heritage &&
          place.serverPlaceId != null &&
          !_checkedPlaceIds.contains(place.serverPlaceId),
    );
    final results = await Future.wait(targets.map(_check));
    return results.any((marked) => marked);
  }

  Future<bool> _check(FilmRollPlace place) async {
    final placeId = place.serverPlaceId!;
    try {
      final heritage = await isHeritage(placeId);
      if (!heritage) {
        _checkedPlaceIds.add(placeId);
        return false;
      }
      await _placeRepository.markHeritage(place.id);
      return true;
    } catch (e, st) {
      log(
        '장소 유적지 여부 확인 실패(placeId=$placeId)',
        name: _tag,
        error: e,
        stackTrace: st,
      );
      return false;
    }
  }
}
