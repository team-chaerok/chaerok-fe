import 'package:chaerok/core/design_system/chaerok_colors.dart';
import 'package:chaerok/core/design_system/chaerok_radius.dart';
import 'package:chaerok/core/design_system/chaerok_spacing.dart';
import 'package:chaerok/core/design_system/chaerok_typography.dart';
import 'package:chaerok/features/heritage/presentation/audio/heritage_audio_controller.dart';
import 'package:chaerok/features/heritage/presentation/audio/heritage_audio_player_screen.dart';
import 'package:chaerok/features/home/presentation/models/home_card_data.dart';
import 'package:chaerok/features/home/presentation/widgets/place_image.dart';
import 'package:flutter/material.dart';

/// 화면을 이동해도 유지되는 오디오 미니 플레이어 (Figma F-06).
///
/// 재생 중인 오디오가 없으면 아무 것도 그리지 않는다. 누르면 플레이어(F-04),
/// X를 누르면 재생을 끝낸다.
class HeritageMiniPlayer extends StatelessWidget {
  HeritageMiniPlayer({super.key, HeritageAudioController? controller})
    : controller = controller ?? HeritageAudioController.instance;

  final HeritageAudioController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final track = controller.track;
        if (track == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            ChaerokSpacing.xs,
            0,
            ChaerokSpacing.xs,
            ChaerokSpacing.xs,
          ),
          child: _MiniPlayerCard(controller: controller, track: track),
        );
      },
    );
  }
}

class _MiniPlayerCard extends StatelessWidget {
  const _MiniPlayerCard({required this.controller, required this.track});

  final HeritageAudioController controller;
  final HeritageAudioTrack track;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(ChaerokRadius.lg);
    final status = controller.status;
    final total = controller.duration;
    final progress = total.inMilliseconds <= 0
        ? 0.0
        : (controller.position.inMilliseconds / total.inMilliseconds).clamp(
            0.0,
            1.0,
          );
    final subtitle = switch (status) {
      HeritageAudioStatus.error => '${track.placeTitle} · 재생하지 못했어요',
      HeritageAudioStatus.loading => '${track.placeTitle} · 불러오는 중',
      _ =>
        '${track.placeTitle} · ${formatClockTime(controller.position)} / '
            '${formatClockTime(total)}',
    };

    return Material(
      color: ChaerokColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: ChaerokColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      shadowColor: ChaerokColors.primaryDark.withValues(alpha: 0.2),
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => HeritageAudioPlayerScreen(controller: controller),
          ),
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ChaerokSpacing.sm,
                10,
                ChaerokSpacing.xs,
                10,
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(ChaerokRadius.sm),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: PlaceImage(
                        imageUrl: track.imageUrl ?? track.audio.imageUrl,
                        mood: PlacePlaceholderMood.forest,
                      ),
                    ),
                  ),
                  const SizedBox(width: ChaerokSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ChaerokTypography.bodyMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ChaerokTypography.caption.copyWith(
                            color: ChaerokColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _MainButton(controller: controller),
                  IconButton(
                    tooltip: '재생 끝내기',
                    onPressed: controller.stop,
                    icon: const Icon(
                      Icons.close,
                      size: 20,
                      color: ChaerokColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 2,
                backgroundColor: Colors.transparent,
                color: ChaerokColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 재생/일시정지 버튼. 재생에 실패했으면 다시 시도 버튼으로 바뀐다.
class _MainButton extends StatelessWidget {
  const _MainButton({required this.controller});

  final HeritageAudioController controller;

  @override
  Widget build(BuildContext context) {
    final status = controller.status;
    if (status == HeritageAudioStatus.loading) {
      return const SizedBox(
        width: 40,
        height: 40,
        child: Padding(
          padding: EdgeInsets.all(10),
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: ChaerokColors.primaryDark,
          ),
        ),
      );
    }
    final isError = status == HeritageAudioStatus.error;
    return IconButton.filled(
      tooltip: isError ? '다시 시도' : (controller.isPlaying ? '일시정지' : '재생'),
      onPressed: isError ? controller.retry : controller.togglePlay,
      style: IconButton.styleFrom(
        backgroundColor: ChaerokColors.primaryDark,
        foregroundColor: Colors.white,
        fixedSize: const Size.square(40),
      ),
      iconSize: 20,
      icon: Icon(
        isError
            ? Icons.refresh
            : (controller.isPlaying ? Icons.pause : Icons.play_arrow),
      ),
    );
  }
}
