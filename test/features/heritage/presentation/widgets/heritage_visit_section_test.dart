import 'package:chaerok/features/heritage/presentation/widgets/heritage_visit_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, Widget child) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  group('HeritageVisitRecordCard', () {
    testWidgets('방문 전: 미인증과 코스 포함을 보여 준다', (tester) async {
      await _pump(
        tester,
        const HeritageVisitRecordCard(
          visit: HeritageVisitInfo(isVisited: false, photoCount: 0),
        ),
      );

      expect(find.text('방문 인증'), findsOneWidget);
      expect(find.text('아직 인증하지 않았어요'), findsOneWidget);
      expect(find.text('필름롤 기록'), findsOneWidget);
      expect(find.text('필름롤 코스에 포함'), findsOneWidget);
      expect(find.byIcon(Icons.place), findsOneWidget);
    });

    testWidgets('방문 후: 인증 시각과 사진 장수를 보여 준다', (tester) async {
      await _pump(
        tester,
        HeritageVisitRecordCard(
          visit: HeritageVisitInfo(
            isVisited: true,
            visitedAt: DateTime(2026, 11, 12, 11, 5),
            photoCount: 2,
          ),
        ),
      );

      expect(find.text('11월 12일 11:05 완료'), findsOneWidget);
      expect(find.text('사진 2장'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
    });

    testWidgets('방문 시각을 모르면 완료만 보여 준다', (tester) async {
      await _pump(
        tester,
        const HeritageVisitRecordCard(
          visit: HeritageVisitInfo(isVisited: true, photoCount: 1),
        ),
      );

      expect(find.text('완료'), findsOneWidget);
    });
  });

  group('HeritageSheetActions', () {
    testWidgets('방문 정보가 없으면 길찾기만 보여 준다', (tester) async {
      var directions = 0;
      await _pump(
        tester,
        HeritageSheetActions(onDirections: () => directions++),
      );

      expect(find.text('방문 인증하기'), findsNothing);
      expect(find.text('필름 카메라 열기'), findsNothing);
      await tester.tap(find.text('길찾기'));
      expect(directions, 1);
    });

    testWidgets('방문 전: 방문 인증하기를 누를 수 있고 카메라 버튼은 없다', (tester) async {
      var verified = 0;
      await _pump(
        tester,
        HeritageSheetActions(
          onDirections: () {},
          visit: HeritageVisitInfo(
            isVisited: false,
            photoCount: 0,
            onVerifyVisit: () => verified++,
            onOpenCamera: () {},
          ),
        ),
      );

      expect(find.text('필름 카메라 열기'), findsNothing);
      await tester.tap(find.text('방문 인증하기'));
      expect(verified, 1);
    });

    testWidgets('방문 후: 인증 버튼은 비활성, 카메라 버튼을 누를 수 있다', (tester) async {
      var opened = 0;
      await _pump(
        tester,
        HeritageSheetActions(
          onDirections: () {},
          visit: HeritageVisitInfo(
            isVisited: true,
            photoCount: 1,
            onVerifyVisit: () {},
            onOpenCamera: () => opened++,
          ),
        ),
      );

      final verifyButton = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('이미 방문 인증한 장소예요'),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(verifyButton.onPressed, isNull);

      await tester.tap(find.text('필름 카메라 열기'));
      expect(opened, 1);
    });

    testWidgets('방문 후 필름이 다 차서 카메라 동작이 없으면 카메라 버튼을 숨긴다', (tester) async {
      await _pump(
        tester,
        HeritageSheetActions(
          onDirections: () {},
          visit: const HeritageVisitInfo(isVisited: true, photoCount: 24),
        ),
      );

      expect(find.text('필름 카메라 열기'), findsNothing);
    });
  });
}
