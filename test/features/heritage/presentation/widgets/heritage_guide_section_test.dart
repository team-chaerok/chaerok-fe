import 'package:chaerok/data/models/odii_place_guide_response.dart';
import 'package:chaerok/features/heritage/domain/entity/heritage_guide.dart';
import 'package:chaerok/features/heritage/presentation/widgets/heritage_guide_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _audio = OdiiAudioGuideResponse(
  storyId: 's1',
  title: '공주 공산성',
  audioTitle: '공산성, 웅진 백제의 시간',
  playTime: Duration(seconds: 272),
  audioUrl: 'https://example.com/a.mp3',
);

HeritageGuide _guide(HeritageGuideContent content, {String? overview}) =>
    HeritageGuide(
      placeId: 1,
      title: '공주 공산성',
      historyOverview: overview,
      content: content,
    );

Future<void> _pump(WidgetTester tester, Widget child) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  testWidgets('역사 이야기 제목과 소개 문구를 보여 준다', (tester) async {
    await _pump(
      tester,
      HeritageGuideSection(
        guide: _guide(const HeritageOverviewContent(), overview: '백제의 왕성'),
        onReadScript: (_) {},
      ),
    );

    expect(find.text('역사 이야기'), findsOneWidget);
    expect(find.text('백제의 왕성'), findsOneWidget);
  });

  testWidgets('소개 문구가 없으면 역사 이야기 제목도 숨긴다', (tester) async {
    await _pump(
      tester,
      HeritageGuideSection(
        guide: _guide(const HeritageScriptContent(script: '대본')),
        onReadScript: (_) {},
      ),
    );

    expect(find.text('역사 이야기'), findsNothing);
  });

  testWidgets('Case 3 소개 문구는 역사 이야기가 없을 때 대신 보여 준다', (tester) async {
    await _pump(
      tester,
      HeritageGuideSection(
        guide: _guide(const HeritageOverviewContent(overview: '오래된 사찰')),
        onReadScript: (_) {},
      ),
    );

    expect(find.text('역사 이야기'), findsOneWidget);
    expect(find.text('오래된 사찰'), findsOneWidget);
    expect(find.text('오디오 해설이 없는 장소예요'), findsOneWidget);
  });

  testWidgets('긴 소개 문구는 3줄로 접고 더 보기로 펼친다', (tester) async {
    final longText = List.filled(40, '백제 웅진 시대의 왕성으로 알려진 산성이에요.').join(' ');
    await _pump(
      tester,
      HeritageGuideSection(
        guide: _guide(const HeritageOverviewContent(), overview: longText),
        onReadScript: (_) {},
      ),
    );

    expect(find.text('더 보기'), findsOneWidget);
    expect(tester.widget<Text>(find.text(longText)).maxLines, 3);

    await tester.tap(find.text('더 보기'));
    await tester.pump();

    expect(tester.widget<Text>(find.text(longText)).maxLines, isNull);
    expect(find.text('접기'), findsOneWidget);
  });

  group('Case 1 — 오디오 있음', () {
    testWidgets('재생 시간과 해설 글로 읽기를 보여 주고, 누르면 대본을 넘긴다', (tester) async {
      HeritageScriptArgs? opened;
      await _pump(
        tester,
        HeritageGuideSection(
          guide: _guide(
            const HeritageAudioContent(audio: _audio, script: '대본'),
          ),
          onReadScript: (args) => opened = args,
        ),
      );

      expect(find.text('역사 이야기 듣기'), findsOneWidget);
      expect(find.text('Odii 오디오 가이드 · 4:32'), findsOneWidget);

      await tester.tap(find.text('해설 글로 읽기'));
      expect(opened?.title, '공산성, 웅진 백제의 시간');
      expect(opened?.subtitle, 'Odii 오디오 가이드 해설 대본');
      expect(opened?.script, '대본');
    });

    testWidgets('대본이 없으면 해설 글로 읽기 줄을 숨긴다', (tester) async {
      await _pump(
        tester,
        HeritageGuideSection(
          guide: _guide(const HeritageAudioContent(audio: _audio)),
          onReadScript: (_) {},
        ),
      );

      expect(find.text('해설 글로 읽기'), findsNothing);
    });

    testWidgets('재생 동작이 없으면 재생 버튼을 그리지 않고, 있으면 누를 수 있다', (tester) async {
      await _pump(
        tester,
        HeritageGuideSection(
          guide: _guide(const HeritageAudioContent(audio: _audio)),
          onReadScript: (_) {},
        ),
      );
      expect(find.byTooltip('역사 이야기 재생'), findsNothing);

      var played = false;
      await _pump(
        tester,
        HeritageGuideSection(
          guide: _guide(const HeritageAudioContent(audio: _audio)),
          onReadScript: (_) {},
          onPlayAudio: (_) => played = true,
        ),
      );
      await tester.tap(find.byTooltip('역사 이야기 재생'));
      expect(played, isTrue);
    });
  });

  testWidgets('Case 2 — 카드를 누르면 대본을 넘긴다', (tester) async {
    HeritageScriptArgs? opened;
    await _pump(
      tester,
      HeritageGuideSection(
        guide: _guide(const HeritageScriptContent(script: '해미읍성 대본')),
        onReadScript: (args) => opened = args,
      ),
    );

    expect(find.text('Odii 해설 · 이 장소는 오디오 없이 글로 제공돼요'), findsOneWidget);
    await tester.tap(find.text('해설 글로 읽기'));
    expect(opened?.title, '공주 공산성');
    expect(opened?.subtitle, 'Odii 해설');
    expect(opened?.script, '해미읍성 대본');
  });

  testWidgets('불러오는 중에는 스켈레톤과 안내 문구를 보여 준다', (tester) async {
    await _pump(tester, const HeritageGuideSkeleton());

    expect(find.text('역사 이야기를 불러오는 중이에요'), findsOneWidget);
  });

  testWidgets('역사·유적 배지', (tester) async {
    await _pump(tester, const HeritageBadge());

    expect(find.text('역사·유적'), findsOneWidget);
    expect(find.byIcon(Icons.account_balance), findsOneWidget);
  });
}
