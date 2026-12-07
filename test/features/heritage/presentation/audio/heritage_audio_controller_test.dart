import 'dart:async';

import 'package:chaerok/data/models/odii_place_guide_response.dart';
import 'package:chaerok/features/heritage/presentation/audio/heritage_audio_controller.dart';
import 'package:chaerok/features/heritage/presentation/audio/heritage_audio_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeEngine extends ChangeNotifier implements HeritageAudioEngine {
  _FakeEngine({this.failOpen = false});

  final bool failOpen;
  Uri? openedUrl;
  bool disposed = false;

  /// 지정하면 close가 이 게이트가 열릴 때까지 기다린다(경합 재현용).
  Completer<void>? closeGate;

  @override
  Duration position = Duration.zero;
  @override
  Duration duration = const Duration(seconds: 272);
  @override
  bool isPlaying = false;
  @override
  bool hasError = false;
  @override
  bool isCompleted = false;

  @override
  Future<void> open(Uri url) async {
    openedUrl = url;
    if (failOpen) throw Exception('재생 실패');
  }

  @override
  Future<void> play() async {
    isPlaying = true;
    notifyListeners();
  }

  @override
  Future<void> pause() async {
    isPlaying = false;
    notifyListeners();
  }

  @override
  Future<void> seekTo(Duration to) async {
    position = to;
    notifyListeners();
  }

  @override
  Future<void> close() async {
    disposed = true;
    await closeGate?.future;
  }

  void emitError() {
    hasError = true;
    isPlaying = false;
    notifyListeners();
  }
}

OdiiAudioGuideResponse _audio({String url = 'https://example.com/a.mp3'}) =>
    OdiiAudioGuideResponse(
      storyId: 's1',
      title: '공주 공산성',
      audioTitle: '공산성, 웅진 백제의 시간',
      playTime: const Duration(seconds: 272),
      audioUrl: url,
    );

HeritageAudioTrack _track({
  String url = 'https://example.com/a.mp3',
  int placeId = 1,
}) => HeritageAudioTrack(
  placeId: placeId,
  placeTitle: '공주 공산성',
  audio: _audio(url: url),
);

void main() {
  late List<_FakeEngine> engines;
  late List<bool> failNext;

  HeritageAudioController controller({
    Future<OdiiPlaceGuideResponse> Function(int placeId)? refetchGuide,
  }) {
    engines = [];
    failNext = [];
    return HeritageAudioController(
      engineFactory: () {
        final engine = _FakeEngine(
          failOpen: failNext.isNotEmpty && failNext.removeAt(0),
        );
        engines.add(engine);
        return engine;
      },
      refetchGuide:
          refetchGuide ??
          (_) async => throw UnimplementedError('refetch not expected'),
    );
  }

  test('처음엔 아무 것도 재생하지 않는다', () {
    final c = controller();

    expect(c.status, HeritageAudioStatus.idle);
    expect(c.track, isNull);
  });

  test('start: 주소를 열고 재생한다', () async {
    final c = controller();

    await c.start(_track());

    expect(engines.single.openedUrl, Uri.parse('https://example.com/a.mp3'));
    expect(c.status, HeritageAudioStatus.ready);
    expect(c.isPlaying, isTrue);
    expect(c.track?.placeTitle, '공주 공산성');
    expect(c.duration, const Duration(seconds: 272));
  });

  test('같은 오디오를 다시 start하면 새로 열지 않는다', () async {
    final c = controller();
    await c.start(_track());
    await c.togglePlay();

    await c.start(_track());

    expect(engines, hasLength(1));
    expect(c.isPlaying, isTrue);
  });

  test('다른 오디오를 start하면 이전 엔진을 닫고 새로 연다', () async {
    final c = controller();
    await c.start(_track());

    await c.start(
      HeritageAudioTrack(
        placeId: 2,
        placeTitle: '해미읍성',
        audio: _audio(url: 'https://example.com/b.mp3'),
      ),
    );

    expect(engines, hasLength(2));
    expect(engines.first.disposed, isTrue);
    expect(c.track?.placeId, 2);
  });

  test('열기에 실패하면 오류 상태가 된다 (F-07)', () async {
    final c = controller();
    failNext = [true];

    await c.start(_track());

    expect(c.status, HeritageAudioStatus.error);
    expect(c.isPlaying, isFalse);
  });

  test('재생 중 엔진 오류가 나면 오류 상태가 된다', () async {
    final c = controller();
    await c.start(_track());

    engines.single.emitError();

    expect(c.status, HeritageAudioStatus.error);
  });

  test('togglePlay로 일시정지·재생을 번갈아 한다', () async {
    final c = controller();
    await c.start(_track());

    await c.togglePlay();
    expect(c.isPlaying, isFalse);

    await c.togglePlay();
    expect(c.isPlaying, isTrue);
  });

  test('skip은 10초 단위로 이동하되 처음과 끝을 넘지 않는다', () async {
    final c = controller();
    await c.start(_track());

    await c.skip(const Duration(seconds: 10));
    expect(c.position, const Duration(seconds: 10));

    await c.skip(const Duration(seconds: -30));
    expect(c.position, Duration.zero);

    await c.seekTo(const Duration(seconds: 268));
    await c.skip(const Duration(seconds: 10));
    expect(c.position, const Duration(seconds: 272));
  });

  test('stop: 엔진을 닫고 트랙을 비운다', () async {
    final c = controller();
    await c.start(_track());

    await c.stop();

    expect(engines.single.disposed, isTrue);
    expect(c.track, isNull);
    expect(c.status, HeritageAudioStatus.idle);
  });

  test('retry: Odii를 다시 조회해 새 주소로 재생한다', () async {
    var refetched = 0;
    final c = controller(
      refetchGuide: (placeId) async {
        refetched++;
        return OdiiPlaceGuideResponse(
          placeId: placeId,
          placeTitle: '공주 공산성',
          heritage: true,
          audioAvailable: true,
          audioGuide: _audio(url: 'https://example.com/new.mp3'),
        );
      },
    );
    failNext = [true];
    await c.start(_track());
    expect(c.status, HeritageAudioStatus.error);

    await c.retry();

    expect(refetched, 1);
    expect(engines.last.openedUrl, Uri.parse('https://example.com/new.mp3'));
    expect(c.status, HeritageAudioStatus.ready);
  });

  test('retry: 다시 조회해도 재생할 오디오가 없으면 오류로 남는다', () async {
    final c = controller(
      refetchGuide: (placeId) async => OdiiPlaceGuideResponse(
        placeId: placeId,
        placeTitle: '공주 공산성',
        heritage: true,
        audioAvailable: false,
      ),
    );
    failNext = [true];
    await c.start(_track());

    await c.retry();

    expect(c.status, HeritageAudioStatus.error);
  });

  test('retry 응답 전에 stop하면 늦게 온 결과로 다시 재생하지 않는다', () async {
    final response = Completer<OdiiPlaceGuideResponse>();
    final c = controller(refetchGuide: (_) => response.future);
    failNext = [true];
    await c.start(_track());

    final retrying = c.retry();
    await c.stop();
    response.complete(
      OdiiPlaceGuideResponse(
        placeId: 1,
        placeTitle: '공주 공산성',
        heritage: true,
        audioAvailable: true,
        audioGuide: _audio(url: 'https://example.com/new.mp3'),
      ),
    );
    await retrying;

    expect(engines, hasLength(1));
    expect(c.track, isNull);
    expect(c.status, HeritageAudioStatus.idle);
  });

  test('이전 엔진을 닫는 사이 새 오디오를 start하면 새 엔진만 남는다', () async {
    final c = controller();
    await c.start(_track());
    final gate = Completer<void>();
    engines.single.closeGate = gate;

    final stale = c.start(_track(url: 'https://example.com/b.mp3', placeId: 2));
    final stopping = c.stop();
    await c.start(_track(url: 'https://example.com/c.mp3', placeId: 3));
    gate.complete();
    await stale;
    await stopping;

    expect(engines, hasLength(2));
    expect(engines.last.openedUrl, Uri.parse('https://example.com/c.mp3'));
    expect(c.track?.audio.audioUrl, 'https://example.com/c.mp3');
    expect(c.status, HeritageAudioStatus.ready);
  });
}
