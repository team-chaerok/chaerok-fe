import 'package:shared_preferences/shared_preferences.dart';

/// 유적지 반경 진입 배너에서 사용자가 닫은 장소를 필름롤별로 기억한다.
///
/// 같은 필름롤에서는 닫은 장소의 배너를 다시 띄우지 않고, 새 필름롤에서는
/// 다시 보여 준다. 로컬 전용이다.
class HeritageBannerDismissStore {
  const HeritageBannerDismissStore();

  static String _key(String filmRollId) =>
      'heritage_banner_dismissed_$filmRollId';

  Future<Set<String>> dismissedPlaceIds(String filmRollId) async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_key(filmRollId)) ?? const []).toSet();
  }

  Future<void> dismiss(String filmRollId, String filmRollPlaceId) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = (prefs.getStringList(_key(filmRollId)) ?? const []).toSet()
      ..add(filmRollPlaceId);
    await prefs.setStringList(_key(filmRollId), ids.toList());
  }
}
