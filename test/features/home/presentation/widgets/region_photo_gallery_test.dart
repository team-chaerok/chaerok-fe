import 'package:chaerok/core/design_system/chaerok_colors.dart';
import 'package:chaerok/features/film_roll/domain/entity/film_roll_photo.dart';
import 'package:chaerok/features/film_roll/domain/entity/film_roll_place.dart';
import 'package:chaerok/features/film_roll/presentation/page/visit_capture_screen.dart';
import 'package:chaerok/features/heritage/data/heritage_banner_dismiss_store.dart';
import 'package:chaerok/features/home/presentation/widgets/region_photo_gallery.dart';
import 'package:chaerok/shared/widgets/chaerok_button.dart';
import 'package:chaerok/shared/widgets/chaerok_heritage_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 장소 좌표(36.0/127.0)를 기준으로 반경 안/밖 좌표를 만든다. 기본값은
/// 장소와 동일 좌표(거리 0m, 반경 안).
Position _position({
  double latitude = 36.0,
  double longitude = 127.0,
  double accuracy = 5,
}) => Position(
  latitude: latitude,
  longitude: longitude,
  timestamp: DateTime(2026, 1, 1),
  accuracy: accuracy,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

/// 장소에서 약 300m 떨어진(반경 100m 밖) 좌표.
Position _tooFarPosition() => _position(latitude: 36.0027);

/// 존재하지 않는 파일 경로를 넘기면 `Image.file`이 비동기로 실패하고
/// errorBuilder(회색 슬롯)로 폴백한다 — 실제 이미지 디코딩은 검증 대상이
/// 아니므로 렌더/탭 동작 검증에는 이 폴백 경로로도 충분하다.
FilmRollPlace _place(
  String id, {
  required String category,
  int visitOrder = 0,
  bool isVisited = true,
  bool heritage = false,
}) => FilmRollPlace(
  id: id,
  filmRollId: 'fr1',
  name: '장소 $id',
  address: '충남 어딘가',
  category: category,
  latitude: 36.0,
  longitude: 127.0,
  visitOrder: visitOrder,
  isVisited: isVisited,
  photoCount: 1,
  serverPlaceId: heritage ? 1 : null,
  heritage: heritage,
);

FilmRollPhoto _photo(
  String id, {
  required String placeId,
  required int sequence,
  required DateTime takenAt,
}) => FilmRollPhoto(
  id: id,
  filmRollId: 'fr1',
  filmRollPlaceId: placeId,
  originalPath: '/tmp/$id-original.jpg',
  thumbnailPath: '/tmp/$id-thumb.jpg',
  takenAt: takenAt,
  sequence: sequence,
  isSynced: false,
);

/// 큰 사진은 디코딩 메모리를 줄이려고 `cacheHeight`를 줘서 `FileImage`가
/// `ResizeImage`로 한 번 더 감싸진다 — 어느 쪽이든 실제 `FileImage`까지
/// 벗겨서 파일 경로를 얻는다.
String _filePath(ImageProvider provider) {
  final inner = provider is ResizeImage ? provider.imageProvider : provider;
  return (inner as FileImage).file.path;
}

/// 필름스트립 썸네일(원본이 아닌) `Image.file` 경로만 순서대로 뽑는다.
List<String> _thumbnailPaths(WidgetTester tester) => tester
    .widgetList<Image>(find.byType(Image))
    .map((image) => _filePath(image.image))
    .where((path) => path.contains('-thumb.jpg'))
    .toList();

/// 큰 사진(원본) `Image.file` 경로. 없으면(미리보기/플레이스홀더 상태) null.
String? _heroImagePath(WidgetTester tester) => tester
    .widgetList<Image>(find.byType(Image))
    .map((image) => _filePath(image.image))
    .where((path) => path.contains('-original.jpg'))
    .firstOrNull;

/// 아직 인증(촬영) 전인 필름스트립 빈 프레임(연한 회색 ColoredBox) 찾기.
final Finder _unvisitedTileFinder = find.byWidgetPredicate(
  (widget) => widget is ColoredBox && widget.color == ChaerokColors.border,
);

/// 필름스트립 칸 위 카테고리 태그(라벨 텍스트)의 글자 색 — 선택된 칸은
/// 흰 글자(초록 배경), 아니면 textSecondary(연한 배경)다.
Color? _tagTextColor(WidgetTester tester, String label) =>
    tester.widget<Text>(find.text(label)).style?.color;

void main() {
  // 관광지(p-tour)만 사진 2장(가장 최근 photo-2), 식당(p-food)은 1장(photo-3),
  // 카페(p-cafe)는 아직 인증 전(사진 없음) — 필름스트립은 장소 3칸이어야 한다.
  final places = [
    _place('p-tour', category: 'HERITAGE', visitOrder: 0),
    _place('p-food', category: 'RESTAURANT', visitOrder: 1),
    _place('p-cafe', category: 'CAFE', visitOrder: 2, isVisited: false),
  ];

  final photos = [
    _photo(
      'photo-1',
      placeId: 'p-tour',
      sequence: 1,
      takenAt: DateTime(2026, 1, 1, 9),
    ),
    _photo(
      'photo-2',
      placeId: 'p-tour',
      sequence: 2,
      takenAt: DateTime(2026, 1, 1, 10),
    ),
    _photo(
      'photo-3',
      placeId: 'p-food',
      sequence: 3,
      takenAt: DateTime(2026, 1, 1, 11),
    ),
  ];

  Widget host({
    List<FilmRollPhoto>? overridePhotos,
    List<FilmRollPlace>? overridePlaces,
    Position? currentPosition,
    Future<Position?> Function()? debugFetchCurrentPosition,
  }) => MaterialApp(
    home: Scaffold(
      body: RegionPhotoGallery(
        filmRollId: 'fr1',
        photos: overridePhotos ?? photos,
        places: overridePlaces ?? places,
        onVisitCompleted: () async {},
        currentPosition: currentPosition,
        debugFetchCurrentPosition: debugFetchCurrentPosition,
      ),
    ),
  );

  /// 코스 필수 장소(관광지/식당/카페) 모두 인증 완료한 상태의 장소 목록.
  final allVisitedPlaces = [
    _place('p-tour', category: 'HERITAGE', visitOrder: 0),
    _place('p-food', category: 'RESTAURANT', visitOrder: 1),
    _place('p-cafe', category: 'CAFE', visitOrder: 2),
  ];

  testWidgets('카테고리 태그는 필름스트립 각 칸 위에 개별로 뜨고, 카운터는 전체 사진 수/최대치를 보여준다', (
    tester,
  ) async {
    await tester.pumpWidget(host());

    expect(find.text('관광지'), findsOneWidget);
    expect(find.text('식당'), findsOneWidget);
    expect(find.text('카페'), findsOneWidget);
    expect(find.text('3 / 24'), findsOneWidget);
    expect(find.text('지역 내 최대 24장'), findsOneWidget);
  });

  testWidgets('필름스트립 칸은 사진이 아니라 코스 장소 단위다 — 관광지→식당→카페 순, 인증한 장소는 사진을 보여준다', (
    tester,
  ) async {
    await tester.pumpWidget(host());

    // 관광지는 가장 최근 사진(photo-2), 식당은 photo-3이 대표 썸네일로
    // 뜨고, 아직 인증 전인 카페는 사진 타일이 없다(대신 빈 프레임).
    expect(_thumbnailPaths(tester), [
      '/tmp/photo-2-thumb.jpg',
      '/tmp/photo-3-thumb.jpg',
    ]);
    expect(_unvisitedTileFinder, findsOneWidget);
  });

  testWidgets('필름스트립에서 인증된 다른 장소를 고르면 큰 사진이 그 장소 사진으로 바뀐다', (tester) async {
    await tester.pumpWidget(host());

    // 기본은 관광지 최근 사진(photo-2)이 큰 사진 자리에 있다.
    expect(_heroImagePath(tester), '/tmp/photo-2-original.jpg');

    // 필름스트립에서 식당(photo-3) 타일을 고른다.
    final foodThumb = find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.image is FileImage &&
          (widget.image as FileImage).file.path == '/tmp/photo-3-thumb.jpg',
    );
    await tester.ensureVisible(foodThumb);
    await tester.tap(foodThumb);
    await tester.pump();

    expect(_heroImagePath(tester), '/tmp/photo-3-original.jpg');
  });

  testWidgets('필름스트립 카테고리 태그를 눌러도 사진 타일과 동일하게 큰 사진이 바뀐다', (tester) async {
    await tester.pumpWidget(host());

    // 기본은 관광지 최근 사진(photo-2)이 큰 사진 자리에 있다.
    expect(_heroImagePath(tester), '/tmp/photo-2-original.jpg');

    // 필름스트립 위 "식당" 태그를 누른다(사진 타일이 아니라 태그).
    await tester.ensureVisible(find.text('식당'));
    await tester.tap(find.text('식당'));
    await tester.pump();

    expect(_heroImagePath(tester), '/tmp/photo-3-original.jpg');
    expect(_tagTextColor(tester, '식당'), Colors.white);
  });

  testWidgets('아직 인증하지 않은 장소의 태그를 눌러도 카메라로 이어지지 않고 큰 사진만 그 장소로 넘어간다', (
    tester,
  ) async {
    await tester.pumpWidget(host());

    await tester.ensureVisible(find.text('카페'));
    await tester.tap(find.text('카페'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(VisitCaptureScreen), findsNothing);
    expect(_heroImagePath(tester), isNull);
    expect(find.textContaining('가 볼 장소 · 장소 p-cafe'), findsOneWidget);
    expect(_tagTextColor(tester, '카페'), Colors.white);
  });

  testWidgets('아직 인증하지 않은 장소 타일을 누르면, 반경 안이면 그 장소를 인증하는 카메라 화면이 열린다', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(debugFetchCurrentPosition: () async => _position()),
    );

    await tester.ensureVisible(_unvisitedTileFinder);
    await tester.tap(_unvisitedTileFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final pushed = tester.widget<VisitCaptureScreen>(
      find.byType(VisitCaptureScreen),
    );
    expect(pushed.filmRollId, 'fr1');
    expect(pushed.filmRollPlaceId, 'p-cafe');
  });

  testWidgets('미방문 장소가 반경 밖이면 타일을 눌러도 카메라가 열리지 않고 안내 문구가 스낵바로 뜬다', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(debugFetchCurrentPosition: () async => _tooFarPosition()),
    );

    await tester.ensureVisible(_unvisitedTileFinder);
    await tester.tap(_unvisitedTileFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(VisitCaptureScreen), findsNothing);
    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.text('장소에 더 가까이 가면 방문 인증할 수 있어요'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('현재 위치를 확인하지 못하면 타일을 눌러도 카메라가 열리지 않고 위치 확인 중 문구가 스낵바로 뜬다', (
    tester,
  ) async {
    await tester.pumpWidget(host(debugFetchCurrentPosition: () async => null));

    await tester.ensureVisible(_unvisitedTileFinder);
    await tester.tap(_unvisitedTileFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(VisitCaptureScreen), findsNothing);
    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.text('현재 위치를 확인하는 중이에요'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('미방문 장소가 있으면 hero와 필름스트립 사이에 다음 장소 카드가 이름·주소와 함께 뜬다', (
    tester,
  ) async {
    await tester.pumpWidget(host(currentPosition: _position()));

    expect(find.text('다음 장소'), findsOneWidget);
    expect(find.text('장소 p-cafe'), findsOneWidget);
    expect(find.text('충남 어딘가'), findsOneWidget);
  });

  testWidgets('다음 장소 카드의 방문 인증하기 버튼을 눌러도 필름스트립 탭과 동일한 게이트를 거친다', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(debugFetchCurrentPosition: () async => _tooFarPosition()),
    );

    await tester.tap(find.text('방문 인증하기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(VisitCaptureScreen), findsNothing);
    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.text('장소에 더 가까이 가면 방문 인증할 수 있어요'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('코스 필수 장소를 모두 인증하고 필름이 남으면 다음 장소 카드 대신 자유 촬영 카드가 뜬다', (
    tester,
  ) async {
    await tester.pumpWidget(host(overridePlaces: allVisitedPlaces));

    expect(find.text('다음 장소'), findsNothing);
    expect(find.text('자유 촬영'), findsOneWidget);
    expect(find.text('필름 카메라 열기'), findsOneWidget);
  });

  testWidgets('자유 촬영 버튼을 누르면 위치 확인 없이 바로 카메라가 열린다', (tester) async {
    await tester.pumpWidget(host(overridePlaces: allVisitedPlaces));

    await tester.tap(find.text('필름 카메라 열기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(VisitCaptureScreen), findsOneWidget);
  });

  testWidgets(
    '자유 촬영 버튼 콜백이 첫 Navigator.push가 끝나기 전에 두 번 실행돼도 카메라 화면은 하나만 열린다',
    (tester) async {
      await tester.pumpWidget(host(overridePlaces: allVisitedPlaces));

      // tester.tap()을 두 번 연달아 호출하면 첫 push가 오버레이를 동기적으로
      // 바꿔 두 번째 탭이 아예 히트 테스트조차 되지 않는다 — 실제로 재현하려는
      // 상황(같은 프레임에서 콜백이 두 번 실행되는 경우)과 다르다. 콜백 자체를
      // 직접 두 번 호출해 "첫 push가 끝나기 전에 두 번째 탭이 들어온" 상황을
      // 정확히 흉내낸다.
      final button = tester.widget<ChaerokButton>(
        find.widgetWithText(ChaerokButton, '필름 카메라 열기'),
      );
      button.onPressed!();
      button.onPressed!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(VisitCaptureScreen), findsOneWidget);
    },
  );

  testWidgets('코스를 다 인증했어도 필름을 다 쓰면 안내 카드가 뜨지 않는다', (tester) async {
    final fullPhotos = [
      for (var i = 0; i < 24; i++)
        _photo(
          'photo-$i',
          placeId: 'p-tour',
          sequence: i,
          takenAt: DateTime(2026, 1, 1, 9, i),
        ),
    ];

    await tester.pumpWidget(
      host(overridePlaces: allVisitedPlaces, overridePhotos: fullPhotos),
    );

    expect(find.text('다음 장소'), findsNothing);
    expect(find.text('자유 촬영'), findsNothing);
  });

  testWidgets('필름스트립에서 사진을 고르면 그 칸의 카테고리 태그만 초록(선택) 색으로 바뀐다', (tester) async {
    await tester.pumpWidget(host());

    // 기본은 관광지 최근 사진(photo-2)이 선택돼 있어 관광지 태그만 흰 글자다.
    expect(_tagTextColor(tester, '관광지'), Colors.white);
    expect(_tagTextColor(tester, '식당'), ChaerokColors.textSecondary);

    final foodThumb = find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.image is FileImage &&
          (widget.image as FileImage).file.path == '/tmp/photo-3-thumb.jpg',
    );
    await tester.ensureVisible(foodThumb);
    await tester.tap(foodThumb);
    await tester.pump();

    expect(_tagTextColor(tester, '식당'), Colors.white);
    expect(_tagTextColor(tester, '관광지'), ChaerokColors.textSecondary);
  });

  testWidgets('필름스트립은 내용과 무관하게 항상 검은 필름 띠(스프라켓 구멍) 안에 놓인다', (tester) async {
    await tester.pumpWidget(host());

    // 인증된 장소가 있는 정상 상태에서도 필름 띠 틀 자체는 항상 렌더된다 —
    // 예전엔 사진이 있으면 이 틀 없이 사진만 맨몸으로 떴던 회귀가 있었다.
    expect(find.byKey(const ValueKey('filmStripFrame')), findsOneWidget);
  });

  testWidgets('코스에 담긴 장소가 하나도 없어도 필름 띠 틀은 그대로 보여준다', (tester) async {
    await tester.pumpWidget(
      host(overridePhotos: const [], overridePlaces: const []),
    );

    expect(find.byKey(const ValueKey('filmStripFrame')), findsOneWidget);
  });

  testWidgets(
    '기본 카테고리(관광지)에 찍은 사진이 없으면 큰 사진 자리에 코스에 담긴 관광지 장소를 "가 볼 장소"로 미리 보여준다',
    (tester) async {
      final photosWithoutTourism = [
        _photo(
          'photo-3',
          placeId: 'p-food',
          sequence: 1,
          takenAt: DateTime(2026, 1, 1, 11),
        ),
      ];
      await tester.pumpWidget(host(overridePhotos: photosWithoutTourism));

      expect(find.textContaining('가 볼 장소'), findsOneWidget);
      expect(find.textContaining('장소 p-tour'), findsOneWidget);
    },
  );

  testWidgets('기본 카테고리(관광지)에 찍은 사진이 있으면 장소 미리보기 대신 실제 사진을 보여준다', (
    tester,
  ) async {
    await tester.pumpWidget(host());

    expect(find.textContaining('가 볼 장소'), findsNothing);
  });

  testWidgets('큰 사진을 좌우로 스와이프하면 코스 순서(관광지→식당→카페)대로 넘어가고 태그 선택도 같이 바뀐다', (
    tester,
  ) async {
    await tester.pumpWidget(host());

    expect(_heroImagePath(tester), '/tmp/photo-2-original.jpg');
    expect(_tagTextColor(tester, '관광지'), Colors.white);

    await tester.fling(find.byType(PageView), const Offset(-600, 0), 1000);
    await tester.pumpAndSettle();

    expect(_heroImagePath(tester), '/tmp/photo-3-original.jpg');
    expect(_tagTextColor(tester, '식당'), Colors.white);
    expect(_tagTextColor(tester, '관광지'), ChaerokColors.textSecondary);

    await tester.fling(find.byType(PageView), const Offset(-600, 0), 1000);
    await tester.pumpAndSettle();

    // 아직 인증 전인 카페 차례 — 사진 대신 "가 볼 장소" 미리보기로 넘어간다.
    expect(_heroImagePath(tester), isNull);
    expect(find.textContaining('가 볼 장소 · 장소 p-cafe'), findsOneWidget);
    expect(_tagTextColor(tester, '카페'), Colors.white);
    expect(_tagTextColor(tester, '식당'), ChaerokColors.textSecondary);
  });

  group('유적지 반경 진입 배너 (F-01a)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      HeritageBannerDismissStore.resetForTest();
    });

    final heritagePlaces = [
      _place('p-tour', category: 'HERITAGE', heritage: true, isVisited: false),
    ];

    testWidgets('유적지 반경 안이면 배너를 띄운다', (tester) async {
      await tester.pumpWidget(
        host(
          overridePhotos: const [],
          overridePlaces: heritagePlaces,
          currentPosition: _position(),
        ),
      );
      await tester.pump();

      expect(find.text('장소 p-tour · 역사 이야기 보기'), findsOneWidget);
    });

    testWidgets('반경 밖이거나 유적지가 아니면 배너가 없다', (tester) async {
      await tester.pumpWidget(
        host(
          overridePhotos: const [],
          overridePlaces: heritagePlaces,
          currentPosition: _tooFarPosition(),
        ),
      );
      await tester.pump();
      expect(find.text('가까운 유적지에 왔어요'), findsNothing);

      await tester.pumpWidget(
        host(overridePhotos: const [], currentPosition: _position()),
      );
      await tester.pump();
      expect(find.text('가까운 유적지에 왔어요'), findsNothing);
    });

    testWidgets('닫으면 사라지고, 같은 필름롤에서는 다시 띄우지 않는다', (tester) async {
      await tester.pumpWidget(
        host(
          overridePhotos: const [],
          overridePlaces: heritagePlaces,
          currentPosition: _position(),
        ),
      );
      await tester.pump();

      await tester.tap(find.byTooltip('닫기'));
      await tester.pump();
      expect(find.text('가까운 유적지에 왔어요'), findsNothing);

      // 화면을 새로 열어도(위젯 재생성) 저장된 닫기 기록 때문에 다시 뜨지 않는다.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        host(
          overridePhotos: const [],
          overridePlaces: heritagePlaces,
          currentPosition: _position(),
        ),
      );
      await tester.pump();
      expect(find.text('가까운 유적지에 왔어요'), findsNothing);
    });
  });

  testWidgets('유적지 장소는 큰 사진과 다음 장소 카드에 역사·유적 배지를 보여준다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      host(
        overridePhotos: const [],
        overridePlaces: [
          _place(
            'p-tour',
            category: 'HERITAGE',
            heritage: true,
            isVisited: false,
          ),
        ],
        // 반경 배너와 겹치지 않도록 유적지에서 멀리 떨어진 위치로 둔다.
        currentPosition: _tooFarPosition(),
      ),
    );
    await tester.pump();

    // 큰 사진 1개 + 다음 장소 카드 1개.
    expect(find.byType(ChaerokHeritageBadge), findsNWidgets(2));
  });

  testWidgets('유적지가 아니면 역사·유적 배지가 없다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      host(overridePhotos: const [], currentPosition: _tooFarPosition()),
    );
    await tester.pump();

    expect(find.byType(ChaerokHeritageBadge), findsNothing);
  });
}
