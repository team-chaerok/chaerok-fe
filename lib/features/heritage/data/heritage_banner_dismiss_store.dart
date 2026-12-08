import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _tag = 'HeritageBannerDismissStore';

/// 유적지 반경 진입 배너에서 사용자가 닫은 장소를 필름롤별로 기억한다.
///
/// 같은 필름롤에서는 닫은 장소의 배너를 다시 띄우지 않고, 새 필름롤에서는
/// 다시 보여 준다. 로컬 전용이다.
///
/// 홈 갤러리와 채록길 진행 화면이 동시에 떠 있을 수 있어, 닫은 기록은 앱
/// 실행 동안 메모리에도 두고 [changes]로 알린다. 그래서 한 화면에서 닫으면
/// 다른 화면도 바로 다시 읽고, 디스크 저장이 실패해도 이번 실행에서는 다시
/// 뜨지 않는다.
class HeritageBannerDismissStore {
  const HeritageBannerDismissStore();

  static final Map<String, Set<String>> _memory = {};

  /// 닫은 기록이 바뀔 때마다 값이 오른다. 화면은 이 값을 듣고 다시 읽는다.
  static final ValueNotifier<int> changes = ValueNotifier(0);

  @visibleForTesting
  static void resetForTest() {
    _memory.clear();
    changes.value = 0;
  }

  static String _key(String filmRollId) =>
      'heritage_banner_dismissed_$filmRollId';

  Future<Set<String>> dismissedPlaceIds(String filmRollId) async {
    final prefs = await SharedPreferences.getInstance();
    return {...?prefs.getStringList(_key(filmRollId)), ...?_memory[filmRollId]};
  }

  /// 닫은 장소를 기록한다. 디스크에 저장했으면 true, 실패했으면 false다.
  /// 실패해도 이번 실행 동안은 메모리 기록으로 배너를 다시 띄우지 않는다.
  Future<bool> dismiss(String filmRollId, String filmRollPlaceId) async {
    (_memory[filmRollId] ??= {}).add(filmRollPlaceId);
    changes.value++;
    try {
      final prefs = await SharedPreferences.getInstance();
      final ids = (prefs.getStringList(_key(filmRollId)) ?? const []).toSet()
        ..add(filmRollPlaceId);
      final saved = await prefs.setStringList(_key(filmRollId), ids.toList());
      if (!saved) log('유적지 배너 닫기 기록 저장 실패(false 반환)', name: _tag);
      return saved;
    } catch (e, st) {
      log('유적지 배너 닫기 기록 저장 실패', name: _tag, error: e, stackTrace: st);
      return false;
    }
  }
}
