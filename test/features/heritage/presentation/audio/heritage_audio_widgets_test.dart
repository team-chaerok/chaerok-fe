import 'package:chaerok/data/models/odii_place_guide_response.dart';
import 'package:chaerok/features/heritage/presentation/audio/heritage_audio_controller.dart';
import 'package:chaerok/features/heritage/presentation/audio/heritage_audio_player_screen.dart';
import 'package:chaerok/features/heritage/presentation/audio/heritage_mini_player.dart';
import 'package:chaerok/features/heritage/presentation/heritage_script_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_heritage_audio_engine.dart';

const _track = HeritageAudioTrack(
  placeId: 1,
  placeTitle: '공주 공산성',
  regionName: '공주시',
  script: '백제는 475년 웅진으로 도읍을 옮깁니다.',
  audio: OdiiAudioGuideResponse(
    storyId: 's1',
    title: '공주 공산성',
    audioTitle: '공산성, 웅진 백제의 시간',
    playTime: Duration(seconds: 272),
    audioUrl: 'https://example.com/a.mp3',
  ),
);

HeritageAudioController _controller({bool failOpen = false}) =>
    HeritageAudioController(
      engineFactory: () => FakeHeritageAudioEngine(failOpen: failOpen),
      refetchGuide: (_) async => throw Exception('조회 실패'),
    );

void main() {
  group('플레이어 화면 (F-04)', () {
    testWidgets('제목·장소·재생 시간과 컨트롤을 보여 준다', (tester) async {
      final c = _controller();
      await c.start(_track);
      await tester.pumpWidget(
        MaterialApp(home: HeritageAudioPlayerScreen(controller: c)),
      );

      expect(find.text('역사 이야기'), findsOneWidget);
      expect(find.text('Odii 오디오 가이드'), findsOneWidget);
      expect(find.text('공산성, 웅진 백제의 시간'), findsOneWidget);
      expect(find.text('공주 공산성 · 공주시'), findsOneWidget);
      expect(find.text('00:00'), findsOneWidget);
      expect(find.text('04:32'), findsOneWidget);
      expect(find.text('10초 뒤로'), findsOneWidget);
      expect(find.text('10초 앞으로'), findsOneWidget);
    });

    testWidgets('일시정지·10초 앞으로가 컨트롤러에 반영된다', (tester) async {
      final c = _controller();
      await c.start(_track);
      await tester.pumpWidget(
        MaterialApp(home: HeritageAudioPlayerScreen(controller: c)),
      );

      await tester.tap(find.byTooltip('일시정지'));
      await tester.pump();
      expect(c.isPlaying, isFalse);
      expect(find.byTooltip('재생'), findsOneWidget);

      await tester.tap(find.byTooltip('10초 앞으로'));
      await tester.pump();
      expect(c.position, const Duration(seconds: 10));
      expect(find.text('00:10'), findsOneWidget);
    });

    testWidgets('해설 글로 읽기를 누르면 대본 화면으로 간다', (tester) async {
      final c = _controller();
      await c.start(_track);
      await tester.pumpWidget(
        MaterialApp(home: HeritageAudioPlayerScreen(controller: c)),
      );

      await tester.tap(find.text('해설 글로 읽기'));
      await tester.pumpAndSettle();

      expect(find.byType(HeritageScriptScreen), findsOneWidget);
      expect(find.text('백제는 475년 웅진으로 도읍을 옮깁니다.'), findsOneWidget);
    });

    testWidgets('재생 실패(F-07): 안내와 다시 시도를 보여 주고 컨트롤을 막는다', (tester) async {
      // 오류 카드가 길어 컨트롤까지 한 화면에 보이도록 휴대폰 크기로 맞춘다.
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final c = _controller(failOpen: true);
      await c.start(_track);
      await tester.pumpWidget(
        MaterialApp(home: HeritageAudioPlayerScreen(controller: c)),
      );

      expect(find.text('오디오를 재생하지 못했어요'), findsOneWidget);
      expect(find.text('다시 시도'), findsOneWidget);
      final play = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.play_arrow),
          matching: find.byType(IconButton),
        ),
      );
      expect(play.onPressed, isNull);
      // 해설 글은 실패해도 볼 수 있다.
      expect(find.text('해설 글로 읽기'), findsOneWidget);
    });
  });

  group('미니 플레이어 (F-06)', () {
    testWidgets('재생 중이 아니면 아무 것도 그리지 않는다', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: HeritageMiniPlayer(controller: _controller())),
        ),
      );

      expect(find.byType(InkWell), findsNothing);
    });

    testWidgets('제목·진행 시간과 일시정지·닫기를 보여 준다', (tester) async {
      final c = _controller();
      await c.start(_track);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: HeritageMiniPlayer(controller: c)),
        ),
      );

      expect(find.text('공산성, 웅진 백제의 시간'), findsOneWidget);
      expect(find.text('공주 공산성 · 00:00 / 04:32'), findsOneWidget);

      await tester.tap(find.byTooltip('일시정지'));
      await tester.pump();
      expect(c.isPlaying, isFalse);

      await tester.tap(find.byTooltip('재생 끝내기'));
      await tester.pump();
      expect(c.track, isNull);
      expect(find.text('공산성, 웅진 백제의 시간'), findsNothing);
    });

    testWidgets('누르면 플레이어 화면을 연다', (tester) async {
      final c = _controller();
      await c.start(_track);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: HeritageMiniPlayer(controller: c)),
        ),
      );

      await tester.tap(find.text('공산성, 웅진 백제의 시간'));
      await tester.pumpAndSettle();

      expect(find.byType(HeritageAudioPlayerScreen), findsOneWidget);
    });
  });
}
