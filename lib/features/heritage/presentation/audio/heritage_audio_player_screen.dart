import 'dart:async';

import 'package:chaerok/core/design_system/chaerok_colors.dart';
import 'package:chaerok/core/design_system/chaerok_radius.dart';
import 'package:chaerok/core/design_system/chaerok_spacing.dart';
import 'package:chaerok/core/design_system/chaerok_typography.dart';
import 'package:chaerok/features/heritage/presentation/audio/heritage_audio_controller.dart';
import 'package:chaerok/features/heritage/presentation/heritage_script_screen.dart';
import 'package:chaerok/features/heritage/presentation/widgets/heritage_guide_section.dart';
import 'package:chaerok/features/home/presentation/models/home_card_data.dart';
import 'package:chaerok/features/home/presentation/widgets/place_image.dart';
import 'package:chaerok/shared/widgets/chaerok_appbar.dart';
import 'package:chaerok/shared/widgets/chaerok_heritage_badge.dart';
import 'package:chaerok/shared/widgets/chaerok_loading_indicator.dart';
import 'package:flutter/material.dart';

/// 재생 시간을 `mm:ss`로 표시한다 (예: 72초 → `01:12`).
String formatClockTime(Duration duration) {
  final minutes = duration.inMinutes.toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

/// 「해설 글로 읽기」 화면을 연다.
void openHeritageTrackScript(BuildContext context, HeritageAudioTrack track) {
  final script = track.script;
  if (script == null) return;
  unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HeritageScriptScreen(
          args: HeritageScriptArgs(
            title: track.title,
            subtitle: 'Odii 오디오 가이드 해설 대본',
            script: script,
          ),
        ),
      ),
    ),
  );
}

/// 오디오 가이드 플레이어 (Figma F-04, 재생 실패 시 F-07).
class HeritageAudioPlayerScreen extends StatelessWidget {
  HeritageAudioPlayerScreen({super.key, HeritageAudioController? controller})
    : controller = controller ?? HeritageAudioController.instance;

  final HeritageAudioController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ChaerokColors.background,
      appBar: const ChaerokAppbar(title: '역사 이야기'),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final track = controller.track;
          if (track == null) return const SizedBox.shrink();
          final hasError = controller.status == HeritageAudioStatus.error;
          final subtitle = [
            track.placeTitle,
            if (track.regionName != null) track.regionName!,
          ].join(' · ');

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              ChaerokSpacing.xl,
              ChaerokSpacing.xs,
              ChaerokSpacing.xl,
              ChaerokSpacing.xxl,
            ),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(ChaerokRadius.lg),
                child: SizedBox(
                  height: 230,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PlaceImage(
                        imageUrl: track.imageUrl ?? track.audio.imageUrl,
                        mood: PlacePlaceholderMood.forest,
                      ),
                      const Positioned(
                        top: ChaerokSpacing.sm,
                        left: ChaerokSpacing.sm,
                        child: ChaerokHeritageBadge(),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: ChaerokSpacing.lg),
              Text(
                'Odii 오디오 가이드',
                style: ChaerokTypography.caption.copyWith(
                  color: ChaerokColors.textSecondary,
                ),
              ),
              const SizedBox(height: ChaerokSpacing.xxs),
              Text(track.title, style: ChaerokTypography.titleLarge),
              const SizedBox(height: ChaerokSpacing.xxs),
              Text(
                subtitle,
                style: ChaerokTypography.bodyMedium.copyWith(
                  color: ChaerokColors.textSecondary,
                ),
              ),
              const SizedBox(height: ChaerokSpacing.xl),
              if (hasError)
                _PlaybackErrorCard(onRetry: controller.retry)
              else
                _SeekBar(controller: controller),
              const SizedBox(height: ChaerokSpacing.md),
              _Controls(controller: controller, enabled: !hasError),
              if (track.script != null) ...[
                const SizedBox(height: ChaerokSpacing.xl),
                OutlinedButton.icon(
                  onPressed: () => openHeritageTrackScript(context, track),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ChaerokColors.primaryDark,
                    minimumSize: const Size.fromHeight(48),
                    side: const BorderSide(color: ChaerokColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(ChaerokRadius.md),
                    ),
                  ),
                  icon: const Icon(Icons.article, size: 18),
                  label: Text(
                    '해설 글로 읽기',
                    style: ChaerokTypography.bodyMedium.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SeekBar extends StatelessWidget {
  const _SeekBar({required this.controller});

  final HeritageAudioController controller;

  @override
  Widget build(BuildContext context) {
    final total = controller.duration;
    final position = controller.position > total ? total : controller.position;
    final max = total.inMilliseconds.toDouble();
    final timeStyle = ChaerokTypography.caption.copyWith(
      color: ChaerokColors.textSecondary,
    );
    return Column(
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            activeTrackColor: ChaerokColors.primary,
            inactiveTrackColor: ChaerokColors.border,
            thumbColor: ChaerokColors.primaryDark,
            overlayShape: SliderComponentShape.noOverlay,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
          ),
          child: Slider(
            value: max <= 0 ? 0 : position.inMilliseconds.toDouble(),
            max: max <= 0 ? 1 : max,
            onChanged: max <= 0
                ? null
                : (value) =>
                      controller.seekTo(Duration(milliseconds: value.round())),
          ),
        ),
        const SizedBox(height: ChaerokSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(formatClockTime(position), style: timeStyle),
            Text(formatClockTime(total), style: timeStyle),
          ],
        ),
      ],
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.controller, required this.enabled});

  final HeritageAudioController controller;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final isLoading = controller.status == HeritageAudioStatus.loading;
    final canControl =
        enabled && controller.status == HeritageAudioStatus.ready;
    final labelStyle = ChaerokTypography.caption.copyWith(
      color: ChaerokColors.textSecondary,
    );
    const step = Duration(seconds: 10);

    Widget skipButton({
      required IconData icon,
      required String label,
      required Duration delta,
    }) {
      return SizedBox(
        width: 80,
        child: Column(
          children: [
            IconButton(
              tooltip: label,
              iconSize: 32,
              color: ChaerokColors.primaryDark,
              onPressed: canControl ? () => controller.skip(delta) : null,
              icon: Icon(icon),
            ),
            Text(label, style: labelStyle),
          ],
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        skipButton(icon: Icons.replay_10, label: '10초 뒤로', delta: -step),
        const SizedBox(width: ChaerokSpacing.md),
        if (isLoading)
          const SizedBox(
            width: 68,
            height: 68,
            child: Center(child: ChaerokLoadingIndicator()),
          )
        else
          IconButton.filled(
            tooltip: controller.isPlaying ? '일시정지' : '재생',
            onPressed: canControl ? controller.togglePlay : null,
            style: IconButton.styleFrom(
              backgroundColor: ChaerokColors.primaryDark,
              foregroundColor: Colors.white,
              disabledBackgroundColor: ChaerokColors.border,
              disabledForegroundColor: Colors.white,
              fixedSize: const Size.square(68),
            ),
            iconSize: 32,
            icon: Icon(controller.isPlaying ? Icons.pause : Icons.play_arrow),
          ),
        const SizedBox(width: ChaerokSpacing.md),
        skipButton(icon: Icons.forward_10, label: '10초 앞으로', delta: step),
      ],
    );
  }
}

/// 음원 재생 실패 안내 (Figma F-07).
class _PlaybackErrorCard extends StatelessWidget {
  const _PlaybackErrorCard({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(ChaerokSpacing.lg),
      decoration: BoxDecoration(
        color: ChaerokColors.surface,
        borderRadius: BorderRadius.circular(ChaerokRadius.lg),
        border: Border.all(color: ChaerokColors.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline,
            size: 28,
            color: ChaerokColors.textSecondary,
          ),
          const SizedBox(height: ChaerokSpacing.xs),
          Text(
            '오디오를 재생하지 못했어요',
            style: ChaerokTypography.bodyMedium.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: ChaerokSpacing.xxs),
          Text(
            '네트워크 상태를 확인하고 다시 시도해 주세요.\n'
            '해설 글과 방문 인증·촬영은 그대로 이용할 수 있어요.',
            textAlign: TextAlign.center,
            style: ChaerokTypography.caption.copyWith(
              color: ChaerokColors.textSecondary,
            ),
          ),
          const SizedBox(height: ChaerokSpacing.sm),
          OutlinedButton.icon(
            onPressed: onRetry,
            style: OutlinedButton.styleFrom(
              foregroundColor: ChaerokColors.primaryDark,
              minimumSize: const Size(0, 44),
              side: const BorderSide(color: ChaerokColors.border),
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.refresh, size: 18),
            label: Text(
              '다시 시도',
              style: ChaerokTypography.bodyMedium.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
