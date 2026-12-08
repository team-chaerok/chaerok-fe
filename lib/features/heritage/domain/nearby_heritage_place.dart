import 'package:chaerok/features/film_roll/domain/entity/film_roll_place.dart';
import 'package:geolocator/geolocator.dart';

/// 유적지 반경 진입 배너를 띄우는 거리(m).
///
/// 기획·백엔드와 값이 확정되지 않아 방문 인증 반경(100m)과 같게 임시로 둔다.
const double kHeritageNearbyRadiusMeters = 100;

/// 현재 위치에서 [radiusMeters] 안에 있는 유적지 모드 대상 장소 중 가장 가까운
/// 곳을 찾는다. 위치는 서버로 보내지 않고 앱에서만 판단한다.
///
/// [dismissedPlaceIds]는 이번 필름롤에서 사용자가 배너를 닫은 장소 id로, 다시
/// 띄우지 않는다. 위치를 모르면 null을 반환한다.
FilmRollPlace? findNearbyHeritagePlace({
  required double? latitude,
  required double? longitude,
  required List<FilmRollPlace> places,
  Set<String> dismissedPlaceIds = const {},
  double radiusMeters = kHeritageNearbyRadiusMeters,
}) {
  if (latitude == null || longitude == null) return null;

  FilmRollPlace? nearest;
  var nearestDistance = double.infinity;
  for (final place in places) {
    if (!place.isHeritageModeEligible) continue;
    if (dismissedPlaceIds.contains(place.id)) continue;
    final distance = Geolocator.distanceBetween(
      latitude,
      longitude,
      place.latitude,
      place.longitude,
    );
    if (distance <= radiusMeters && distance < nearestDistance) {
      nearest = place;
      nearestDistance = distance;
    }
  }
  return nearest;
}
