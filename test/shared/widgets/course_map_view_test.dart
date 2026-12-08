import 'dart:math' as math;

import 'package:chaerok/data/models/course_place_response.dart';
import 'package:chaerok/shared/widgets/course_map_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CoursePlaceResponse _place({
  String title = '테스트 장소',
  double? latitude,
  double? longitude,
}) {
  return CoursePlaceResponse(
    source: 'kakao',
    title: title,
    categoryGroup: '카페',
    address: '주소',
    latitude: latitude,
    longitude: longitude,
  );
}

void main() {
  group('CourseMapMarker.fromCoursePlaces', () {
    test('좌표가 있는 장소는 모두 마커로 변환된다', () {
      final markers = CourseMapMarker.fromCoursePlaces([
        _place(title: 'A', latitude: 37.1, longitude: 127.1),
        _place(title: 'B', latitude: 37.2, longitude: 127.2),
      ]);

      expect(markers, hasLength(2));
      expect(markers[0].title, 'A');
      expect(markers[1].title, 'B');
    });

    test('좌표가 둘 다 없는 장소는 건너뛴다', () {
      final markers = CourseMapMarker.fromCoursePlaces([
        _place(latitude: 37.1, longitude: 127.1),
        _place(),
      ]);

      expect(markers, hasLength(1));
    });

    test('latitude가 NaN이면 건너뛴다', () {
      final markers = CourseMapMarker.fromCoursePlaces([
        _place(latitude: double.nan, longitude: 127.1),
      ]);

      expect(markers, isEmpty);
    });

    test('longitude가 Infinity이면 건너뛴다', () {
      final markers = CourseMapMarker.fromCoursePlaces([
        _place(latitude: 37.1, longitude: double.infinity),
      ]);

      expect(markers, isEmpty);
    });

    test('latitude가 유효 범위(-90~90)를 벗어나면 건너뛴다', () {
      final markers = CourseMapMarker.fromCoursePlaces([
        _place(latitude: 90.1, longitude: 127.1),
      ]);

      expect(markers, isEmpty);
    });

    test('longitude가 유효 범위(-180~180)를 벗어나면 건너뛴다', () {
      final markers = CourseMapMarker.fromCoursePlaces([
        _place(latitude: 37.1, longitude: -180.1),
      ]);

      expect(markers, isEmpty);
    });

    test('경계값(latitude 90, longitude 180)은 유효한 좌표로 포함된다', () {
      final markers = CourseMapMarker.fromCoursePlaces([
        _place(latitude: 90, longitude: 180),
      ]);

      expect(markers, hasLength(1));
    });

    test('order는 필터링 여부와 무관하게 원래 목록에서의 위치(1-based)를 유지한다', () {
      final markers = CourseMapMarker.fromCoursePlaces([
        _place(title: '첫 번째', latitude: 37.1, longitude: 127.1),
        _place(title: '좌표없음'),
        _place(title: '세 번째', latitude: 37.3, longitude: 127.3),
      ]);

      expect(markers, hasLength(2));
      expect(markers[0].order, 1);
      expect(markers[1].order, 3);
    });
  });

  group('CourseMapView', () {
    testWidgets('유효 좌표가 하나도 없으면 지도 대신 안내 문구를 보여준다', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: CourseMapView(places: [_place()])),
      );

      expect(find.text('지도에 표시할 위치 정보가 없어요'), findsOneWidget);
    });
  });

  group('CourseMapMarker 순번', () {
    test('좌표가 없어 제외된 장소가 있어도 남은 마커는 원래 코스 순번을 유지한다', () {
      final markers = CourseMapMarker.fromCoursePlaces([
        _place(title: 'A', latitude: 37.1, longitude: 127.1),
        _place(title: 'B'),
        _place(title: 'C', latitude: 37.3, longitude: 127.3),
      ]);

      expect(markers.map((m) => m.order), [1, 3]);
    });
  });

  group('CourseMapCameraTarget.resolve', () {
    final markers = CourseMapMarker.fromCoursePlaces([
      _place(title: 'A', latitude: 37.1, longitude: 127.1),
      _place(title: 'B', latitude: 37.2, longitude: 127.2),
      _place(title: 'C', latitude: 37.3, longitude: 127.3),
    ]);

    test('마커가 없으면 null', () {
      expect(CourseMapCameraTarget.resolve(const []), isNull);
    });

    test('강조 순번이 없고 두 곳 이상이면 전체가 보이도록 맞춘다', () {
      final target = CourseMapCameraTarget.resolve(markers)!;

      expect(target.isFit, isTrue);
      expect(target.fitPoints, hasLength(3));
    });

    test('강조 순번이 있으면 그 마커 하나를 비춘다', () {
      final target = CourseMapCameraTarget.resolve(markers, focusOrder: 2)!;

      expect(target.isFit, isFalse);
      expect(target.center!.title, 'B');
    });

    test('강조 순번에 해당하는 마커가 없으면 전체 보기로 대체한다', () {
      final target = CourseMapCameraTarget.resolve(markers, focusOrder: 9)!;

      expect(target.isFit, isTrue);
    });

    test('마커가 하나뿐이면 그곳을 비춘다', () {
      final target = CourseMapCameraTarget.resolve([markers.first])!;

      expect(target.isFit, isFalse);
      expect(target.center!.title, 'A');
    });
  });

  group('CourseMapCameraTarget.withBottomInset', () {
    const a = CourseMapMarker(
      title: 'A',
      latitude: 36.46,
      longitude: 127.10,
      order: 1,
    );
    const b = CourseMapMarker(
      title: 'B',
      latitude: 36.44,
      longitude: 127.14,
      order: 2,
    );

    test('가리는 영역이 없으면 그대로다', () {
      const target = CourseMapCameraTarget.fit([a, b]);

      final adjusted = target.withBottomInset(viewHeight: 700, bottomInset: 0);

      expect(adjusted.fitPoints, [a, b]);
    });

    test('전체 보기: 아래가 가려진 비율만큼 남쪽에 기준점을 더해 마커를 위로 올린다', () {
      const target = CourseMapCameraTarget.fit([a, b]);

      // 700 중 아래 350이 가려지면 보이는 영역(350)에 장소 범위(0.02도)가 들어가도록
      // 같은 만큼(0.02도) 남쪽으로 넓힌다.
      final adjusted = target.withBottomInset(
        viewHeight: 700,
        bottomInset: 350,
      );

      expect(adjusted.isFit, isTrue);
      expect(adjusted.fitPoints.take(2), [a, b]);
      final anchor = adjusted.fitPoints.last;
      expect(anchor.latitude, closeTo(36.42, 1e-9));
      expect(anchor.longitude, closeTo(127.12, 1e-9));
    });

    test('한 곳 비추기: 중심을 남쪽으로 옮겨 마커가 가려지지 않는 영역에 오게 한다', () {
      const target = CourseMapCameraTarget.center(a);

      final adjusted = target.withBottomInset(
        viewHeight: 700,
        bottomInset: 300,
      );

      expect(adjusted.isFit, isFalse);
      expect(adjusted.center!.latitude, lessThan(a.latitude));
      expect(adjusted.center!.longitude, a.longitude);
      expect(adjusted.center!.order, a.order);
    });

    /// 지도 SDK의 맞춤을 흉내 내, 맞춘 뒤 가장 남쪽 장소가 화면 위에서 몇 px
    /// 아래에 오는지 계산한다(맞춤 범위의 북쪽 끝이 위쪽 여백에 닿는다).
    double southernMarkerY(
      CourseMapCameraTarget adjusted,
      List<CourseMapMarker> markers, {
      required double width,
      required double height,
      required double padding,
    }) {
      final lats = adjusted.fitPoints.map((m) => m.latitude);
      final lons = adjusted.fitPoints.map((m) => m.longitude);
      final maxLat = lats.reduce(math.max);
      final latSpan = maxLat - lats.reduce(math.min);
      final lonSpan = lons.reduce(math.max) - lons.reduce(math.min);
      final cosLat = math.cos(maxLat * math.pi / 180);
      final scale = math.min(
        (width - 2 * padding) / (lonSpan * cosLat),
        (height - 2 * padding) / latSpan,
      );
      final southern = markers.map((m) => m.latitude).reduce(math.min);
      return padding + (maxLat - southern) * scale;
    }

    test('동서로 긴 코스도 장소가 가려진 영역 위에 온다', () {
      const west = CourseMapMarker(
        title: 'W',
        latitude: 36.450,
        longitude: 127.00,
        order: 1,
      );
      const east = CourseMapMarker(
        title: 'E',
        latitude: 36.452,
        longitude: 127.20,
        order: 2,
      );
      const target = CourseMapCameraTarget.fit([west, east]);

      final adjusted = target.withBottomInset(
        viewHeight: 800,
        viewWidth: 400,
        bottomInset: 300,
        fitPadding: 80,
      );

      final y = southernMarkerY(
        adjusted,
        [west, east],
        width: 400,
        height: 800,
        padding: 80,
      );
      expect(y, lessThanOrEqualTo(800 - 300 - 80 + 1e-6));
    });

    test('가림이 지도 높이의 절반을 넘어도 장소가 가려진 영역 위에 온다', () {
      const target = CourseMapCameraTarget.fit([a, b]);

      final adjusted = target.withBottomInset(
        viewHeight: 800,
        viewWidth: 400,
        bottomInset: 500,
        fitPadding: 80,
      );

      final y = southernMarkerY(
        adjusted,
        [a, b],
        width: 400,
        height: 800,
        padding: 80,
      );
      expect(y, lessThanOrEqualTo(800 - 500 - 80 + 1e-6));
    });

    test('가려진 높이가 지도보다 커도 계산이 깨지지 않는다', () {
      const target = CourseMapCameraTarget.fit([a, b]);

      final adjusted = target.withBottomInset(
        viewHeight: 300,
        bottomInset: 500,
      );

      expect(adjusted.fitPoints.last.latitude.isFinite, isTrue);
    });
  });
}
