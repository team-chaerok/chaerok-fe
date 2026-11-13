import 'package:chaerok/features/heritage/presentation/widgets/heritage_nearby_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('장소명을 보여 주고, 본문 탭과 닫기를 구분한다', (tester) async {
    var opened = 0;
    var dismissed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HeritageNearbyBanner(
            placeName: '공주 공산성',
            onTap: () => opened++,
            onDismiss: () => dismissed++,
          ),
        ),
      ),
    );

    expect(find.text('가까운 유적지에 왔어요'), findsOneWidget);
    expect(find.text('공주 공산성 · 역사 이야기 보기'), findsOneWidget);

    await tester.tap(find.text('공주 공산성 · 역사 이야기 보기'));
    expect(opened, 1);

    await tester.tap(find.byTooltip('닫기'));
    expect(dismissed, 1);
    expect(opened, 1);
  });

  testWidgets('방문 인증 후 스낵바: 문구와 역사 이야기 보기 동작', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showHeritageVisitedSnackBar(
                context,
                placeName: '공주 공산성',
                onOpenStory: () => opened++,
              ),
              child: const Text('show'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('show'));
    await tester.pumpAndSettle();

    expect(find.text('공주 공산성 방문을 기록했어요'), findsOneWidget);
    await tester.tap(find.text('역사 이야기 보기'));
    expect(opened, 1);
  });
}
