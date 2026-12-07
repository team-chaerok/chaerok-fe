import 'package:chaerok/features/home/presentation/models/home_card_data.dart';
import 'package:chaerok/features/home/presentation/widgets/recommended_place_card.dart';
import 'package:chaerok/shared/widgets/chaerok_heritage_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

RecommendedPlaceSummaryData _data({bool isHeritage = false}) =>
    RecommendedPlaceSummaryData(
      name: '공주 공산성',
      category: '역사·문화',
      distance: '350m',
      placeholderMood: PlacePlaceholderMood.forest,
      isHeritage: isHeritage,
    );

Future<void> _pump(WidgetTester tester, Widget card) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: ListView(children: [card])),
    ),
  );
}

void main() {
  for (final featured in [true, false]) {
    final kind = featured ? '큰 카드' : '작은 카드';

    testWidgets('$kind: 유적지면 역사·유적 배지를 보여 준다', (tester) async {
      await _pump(
        tester,
        RecommendedPlaceCard(
          data: _data(isHeritage: true),
          isFeatured: featured,
          onTap: () {},
        ),
      );

      expect(find.byType(ChaerokHeritageBadge), findsOneWidget);
      expect(find.text('350m'), findsOneWidget);
    });

    testWidgets('$kind: 유적지가 아니면 배지가 없다', (tester) async {
      await _pump(
        tester,
        RecommendedPlaceCard(data: _data(), isFeatured: featured, onTap: () {}),
      );

      expect(find.byType(ChaerokHeritageBadge), findsNothing);
    });
  }

  testWidgets('작은 카드: 좁은 폭에서도 배지와 거리가 넘치지 않는다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 220,
              child: RecommendedPlaceCard(
                data: _data(isHeritage: true),
                isFeatured: false,
                onTap: () {},
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(ChaerokHeritageBadge), findsOneWidget);
    expect(find.text('350m'), findsOneWidget);
  });
}
