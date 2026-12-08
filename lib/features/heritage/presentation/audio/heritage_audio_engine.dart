import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

/// 오디오 한 곡을 재생하는 엔진. [HeritageAudioController]가 쓰며, 재생
/// 라이브러리를 바꿔도 이 인터페이스만 다시 구현하면 된다.
abstract class HeritageAudioEngine implements Listenable {
  /// [url]을 열어 재생 준비를 한다. 실패하면 예외를 던진다.
  Future<void> open(Uri url);
  Future<void> play();
  Future<void> pause();
  Future<void> seekTo(Duration to);

  /// 엔진을 닫는다. 닫은 뒤에는 다시 쓰지 않는다.
  Future<void> close();

  Duration get position;

  /// 아직 모르면 [Duration.zero].
  Duration get duration;
  bool get isPlaying;
  bool get hasError;
  bool get isCompleted;
}

/// 이미 의존성에 있는 `video_player`로 오디오 URL을 재생하는 엔진.
/// 화면(텍스처)은 쓰지 않고 소리만 재생한다.
class VideoPlayerAudioEngine extends ChangeNotifier
    implements HeritageAudioEngine {
  VideoPlayerController? _controller;

  VideoPlayerValue? get _value => _controller?.value;

  @override
  Future<void> open(Uri url) async {
    final controller = VideoPlayerController.networkUrl(url);
    _controller = controller;
    controller.addListener(notifyListeners);
    await controller.initialize();
  }

  @override
  Future<void> play() async => _controller?.play();

  @override
  Future<void> pause() async => _controller?.pause();

  @override
  Future<void> seekTo(Duration to) async => _controller?.seekTo(to);

  @override
  Future<void> close() async {
    final controller = _controller;
    _controller = null;
    if (controller == null) return;
    controller.removeListener(notifyListeners);
    await controller.dispose();
  }

  @override
  Duration get position => _value?.position ?? Duration.zero;

  @override
  Duration get duration => _value?.duration ?? Duration.zero;

  @override
  bool get isPlaying => _value?.isPlaying ?? false;

  @override
  bool get hasError => _value?.hasError ?? false;

  @override
  bool get isCompleted => _value?.isCompleted ?? false;
}
