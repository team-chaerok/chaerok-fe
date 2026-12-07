import 'dart:async';
import 'dart:developer';

import 'package:chaerok/data/models/odii_place_guide_response.dart';
import 'package:chaerok/data/remote/heritage_api.dart';
import 'package:chaerok/features/heritage/presentation/audio/heritage_audio_engine.dart';
import 'package:flutter/foundation.dart';

const _tag = 'HeritageAudioController';

/// 재생할 오디오 가이드 한 곡과 화면에 보여 줄 장소 정보.
class HeritageAudioTrack {
  const HeritageAudioTrack({
    required this.placeId,
    required this.placeTitle,
    required this.audio,
    this.regionName,
    this.imageUrl,
    this.script,
  });

  final int placeId;
  final String placeTitle;
  final OdiiAudioGuideResponse audio;
  final String? regionName;
  final String? imageUrl;

  /// 「해설 글로 읽기」에 쓸 정리된 대본. 없으면 null.
  final String? script;

  String get title => audio.audioTitle ?? audio.title;

  HeritageAudioTrack withAudio(OdiiAudioGuideResponse audio) =>
      HeritageAudioTrack(
        placeId: placeId,
        placeTitle: placeTitle,
        audio: audio,
        regionName: regionName,
        imageUrl: imageUrl,
        script: script,
      );
}

enum HeritageAudioStatus { idle, loading, ready, error }

/// 앱 전체에서 하나만 재생하는 Odii 오디오 가이드 상태.
///
/// 플레이어 화면(F-04)과 미니 플레이어(F-06)가 같은 인스턴스를 본다. 앱을
/// 내렸을 때의 재생과 잠금화면 컨트롤은 지원하지 않는다.
///
/// `audioUrl`은 만료 여부를 알 수 없어 저장하지 않는다. 재생에 실패하면
/// [retry]가 Odii를 다시 조회해 새 주소로 재생한다(F-07).
class HeritageAudioController extends ChangeNotifier {
  HeritageAudioController({
    HeritageAudioEngine Function()? engineFactory,
    Future<OdiiPlaceGuideResponse> Function(int placeId)? refetchGuide,
  }) : _engineFactory = engineFactory ?? VideoPlayerAudioEngine.new,
       _refetchGuide = refetchGuide ?? _defaultRefetchGuide;

  static final HeritageAudioController instance = HeritageAudioController();

  static Future<OdiiPlaceGuideResponse> _defaultRefetchGuide(int placeId) =>
      HeritageApi.getOdiiGuide(placeId).timeout(const Duration(seconds: 12));

  final HeritageAudioEngine Function() _engineFactory;
  final Future<OdiiPlaceGuideResponse> Function(int placeId) _refetchGuide;

  HeritageAudioEngine? _engine;

  /// 진행 중인 [start]/[stop]을 구분하는 번호. 앞선 요청이 늦게 끝나도 최신
  /// 상태를 덮어쓰지 않게 한다.
  int _generation = 0;

  HeritageAudioTrack? _track;
  HeritageAudioStatus _status = HeritageAudioStatus.idle;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _isPlaying = false;

  HeritageAudioTrack? get track => _track;
  HeritageAudioStatus get status => _status;
  Duration get position => _position;
  bool get isPlaying => _isPlaying;

  /// 엔진이 길이를 알려 주기 전에는 서버의 `playTime`을 쓴다.
  Duration get duration => _duration > Duration.zero
      ? _duration
      : (_track?.audio.playTime ?? _duration);

  /// [track]을 재생한다. 이미 같은 오디오를 열어 두었으면 이어서 재생한다.
  Future<void> start(HeritageAudioTrack track) async {
    final current = _track;
    if (current != null &&
        current.placeId == track.placeId &&
        current.audio.storyId == track.audio.storyId &&
        _status == HeritageAudioStatus.ready) {
      if (!_isPlaying) await _engine?.play();
      return;
    }
    await _open(track);
  }

  Future<void> _open(HeritageAudioTrack track) async {
    final generation = ++_generation;
    await _closeEngine();
    // 이전 엔진을 닫는 사이 다른 start/stop이 시작됐으면, 그쪽 상태와 엔진을
    // 덮어쓰지 않도록 여기서 멈춘다.
    if (generation != _generation) return;

    _track = track;
    _status = HeritageAudioStatus.loading;
    _position = Duration.zero;
    _duration = Duration.zero;
    _isPlaying = false;
    notifyListeners();

    final engine = _engineFactory();
    _engine = engine;
    engine.addListener(_onEngineChanged);
    try {
      await engine.open(Uri.parse(track.audio.audioUrl));
      if (generation != _generation) return;
      _status = HeritageAudioStatus.ready;
      await engine.play();
    } catch (e, st) {
      log(
        '오디오 재생 실패(placeId=${track.placeId})',
        name: _tag,
        error: e,
        stackTrace: st,
      );
      if (generation != _generation) return;
      _status = HeritageAudioStatus.error;
      _isPlaying = false;
    }
    _syncFromEngine();
    notifyListeners();
  }

  void _onEngineChanged() {
    final engine = _engine;
    if (engine == null) return;
    if (engine.hasError && _status != HeritageAudioStatus.error) {
      _status = HeritageAudioStatus.error;
    }
    _syncFromEngine();
    notifyListeners();
  }

  void _syncFromEngine() {
    final engine = _engine;
    if (engine == null) return;
    _position = engine.position;
    _duration = engine.duration;
    _isPlaying = _status == HeritageAudioStatus.ready && engine.isPlaying;
  }

  Future<void> togglePlay() async {
    final engine = _engine;
    if (engine == null || _status != HeritageAudioStatus.ready) return;
    if (_isPlaying) {
      await engine.pause();
    } else {
      // 끝까지 들은 뒤 다시 누르면 처음부터 재생한다.
      if (engine.isCompleted) await engine.seekTo(Duration.zero);
      await engine.play();
    }
  }

  Future<void> seekTo(Duration to) async {
    final engine = _engine;
    if (engine == null || _status != HeritageAudioStatus.ready) return;
    final clamped = to < Duration.zero
        ? Duration.zero
        : (to > duration ? duration : to);
    await engine.seekTo(clamped);
  }

  /// 10초 앞/뒤 이동 등 현재 위치 기준 이동.
  Future<void> skip(Duration delta) => seekTo(_position + delta);

  /// 재생을 끝내고 미니 플레이어를 닫는다.
  Future<void> stop() async {
    final generation = ++_generation;
    await _closeEngine();
    // 닫는 사이 새 트랙 재생이 시작됐으면 그 트랙을 지우지 않는다.
    if (generation != _generation) return;
    _track = null;
    _status = HeritageAudioStatus.idle;
    _position = Duration.zero;
    _duration = Duration.zero;
    _isPlaying = false;
    notifyListeners();
  }

  /// Odii를 다시 조회해 새 오디오 주소로 재생한다. 재생할 오디오가 없으면
  /// 오류 상태로 남는다.
  Future<void> retry() async {
    final track = _track;
    if (track == null) return;
    // 재조회 중에 닫기(stop)나 다른 재생(start)이 들어오면 늦게 온 결과를
    // 버린다.
    final generation = ++_generation;
    _status = HeritageAudioStatus.loading;
    notifyListeners();
    try {
      final guide = await _refetchGuide(track.placeId);
      if (generation != _generation) return;
      final audio = guide.audioGuide;
      if (guide.hasPlayableAudio && audio != null) {
        await _open(track.withAudio(audio));
        return;
      }
    } catch (e, st) {
      log(
        '오디오 다시 조회 실패(placeId=${track.placeId})',
        name: _tag,
        error: e,
        stackTrace: st,
      );
    }
    if (generation != _generation) return;
    _status = HeritageAudioStatus.error;
    notifyListeners();
  }

  Future<void> _closeEngine() async {
    final engine = _engine;
    _engine = null;
    if (engine == null) return;
    engine.removeListener(_onEngineChanged);
    await engine.close();
  }

  @override
  void dispose() {
    unawaited(_closeEngine());
    super.dispose();
  }
}
