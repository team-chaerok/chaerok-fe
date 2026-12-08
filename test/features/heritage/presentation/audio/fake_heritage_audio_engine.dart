import 'package:chaerok/features/heritage/presentation/audio/heritage_audio_engine.dart';
import 'package:flutter/foundation.dart';

/// 위젯 테스트용 가짜 엔진. 네트워크·플랫폼 없이 재생 상태만 흉내 낸다.
class FakeHeritageAudioEngine extends ChangeNotifier
    implements HeritageAudioEngine {
  FakeHeritageAudioEngine({this.failOpen = false});

  final bool failOpen;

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
  Future<void> close() async {}
}
