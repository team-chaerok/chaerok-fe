import 'package:chaerok/features/heritage/data/heritage_banner_dismiss_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    HeritageBannerDismissStore.resetForTest();
  });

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

  test('닫으면 변경을 알려 다른 화면이 다시 읽게 한다', () async {
    const store = HeritageBannerDismissStore();
    var notified = 0;
    void listener() => notified++;
    HeritageBannerDismissStore.changes.addListener(listener);
    addTearDown(
      () => HeritageBannerDismissStore.changes.removeListener(listener),
    );

    expect(await store.dismiss('fr1', 'p1'), isTrue);

    expect(notified, 1);
  });

  test('디스크 기록이 사라져도 이번 실행에서는 닫은 장소를 기억한다', () async {
    const store = HeritageBannerDismissStore();
    await store.dismiss('fr1', 'p1');

    SharedPreferences.setMockInitialValues({});

    expect(await store.dismissedPlaceIds('fr1'), {'p1'});
  });
}
