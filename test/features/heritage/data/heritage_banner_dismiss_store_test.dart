import 'package:chaerok/features/heritage/data/heritage_banner_dismiss_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('닫은 장소를 필름롤별로 기억한다', () async {
    const store = HeritageBannerDismissStore();

    await store.dismiss('fr1', 'p1');
    await store.dismiss('fr1', 'p2');
    await store.dismiss('fr2', 'p9');

    expect(await store.dismissedPlaceIds('fr1'), {'p1', 'p2'});
    expect(await store.dismissedPlaceIds('fr2'), {'p9'});
    expect(await store.dismissedPlaceIds('fr3'), isEmpty);
  });

  test('같은 장소를 두 번 닫아도 한 번만 저장한다', () async {
    const store = HeritageBannerDismissStore();

    await store.dismiss('fr1', 'p1');
    await store.dismiss('fr1', 'p1');

    expect(await store.dismissedPlaceIds('fr1'), {'p1'});
  });
}
