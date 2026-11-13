import 'package:chaerok/core/design_system/chaerok_colors.dart';
import 'package:chaerok/core/design_system/chaerok_radius.dart';
import 'package:chaerok/core/design_system/chaerok_spacing.dart';
import 'package:chaerok/core/design_system/chaerok_typography.dart';
import 'package:chaerok/data/models/odii_place_guide_response.dart';
import 'package:chaerok/features/heritage/domain/entity/heritage_guide.dart';
import 'package:flutter/material.dart';

final TextStyle _bodyMediumBold = ChaerokTypography.bodyMedium.copyWith(
  fontWeight: FontWeight.w700,
);

/// 「해설 글로 읽기」 화면에 넘길 값.
class HeritageScriptArgs {
  const HeritageScriptArgs({
    required this.title,
    required this.subtitle,
    required this.script,
  });

  final String title;
  final String subtitle;
  final String script;
}

/// 「역사·유적」 배지 (Figma `Badge/역사·유적`). 사진 위·카드·지도 등에서 쓴다.
class HeritageBadge extends StatelessWidget {
  const HeritageBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        ChaerokSpacing.xs,
        ChaerokSpacing.xxs,
        10,
        ChaerokSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: ChaerokColors.primaryDark,
        borderRadius: BorderRadius.circular(ChaerokRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.account_balance, size: 12, color: Colors.white),
          const SizedBox(width: ChaerokSpacing.xxs),
          Text(
            '역사·유적',
            style: ChaerokTypography.caption.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// 장소 상세 시트의 역사 영역 (Figma F-02 / F-02a / F-03).
///
/// 「역사 이야기」 소개 문구와 Odii 카드(Case 1~3)를 보여 준다.
/// [onPlayAudio]가 null이면 재생 버튼을 그리지 않는다(누를 수 없는 버튼을
/// 남기지 않기 위해서다).
class HeritageGuideSection extends StatelessWidget {
  const HeritageGuideSection({
    super.key,
    required this.guide,
    required this.onReadScript,
    this.onPlayAudio,
  });

  final HeritageGuide guide;
  final ValueChanged<HeritageScriptArgs> onReadScript;
  final ValueChanged<OdiiAudioGuideResponse>? onPlayAudio;

  @override
  Widget build(BuildContext context) {
    final content = guide.content;
    // Case 3의 소개 문구는 Heritage 소개 문구가 없을 때 「역사 이야기」로 대신 쓴다.
    final overview =
        guide.historyOverview ??
        (content is HeritageOverviewContent ? content.overview : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (overview != null) ...[
          const Text('역사 이야기', style: ChaerokTypography.titleMedium),
          const SizedBox(height: ChaerokSpacing.xs),
          _ExpandableText(overview),
          const SizedBox(height: ChaerokSpacing.md),
        ],
        switch (content) {
          HeritageAudioContent() => _AudioCard(
            content: content,
            onPlay: onPlayAudio,
            onReadScript: content.script == null
                ? null
                : () => onReadScript(
                    HeritageScriptArgs(
                      title: content.audio.audioTitle ?? content.audio.title,
                      subtitle: 'Odii 오디오 가이드 해설 대본',
                      script: content.script!,
                    ),
                  ),
          ),
          HeritageScriptContent() => _ScriptCard(
            onTap: () => onReadScript(
              HeritageScriptArgs(
                title: guide.title,
                subtitle: 'Odii 해설',
                script: content.script,
              ),
            ),
          ),
          HeritageOverviewContent() => _NoAudioCard(
            hasOverview: overview != null,
          ),
        },
      ],
    );
  }
}

/// 역사 영역을 불러오는 동안의 스켈레톤 (Figma F-02b).
class HeritageGuideSkeleton extends StatelessWidget {
  const HeritageGuideSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SkeletonBar(width: 120, height: 22),
        const SizedBox(height: 10),
        const _SkeletonBar(height: 14),
        const SizedBox(height: 10),
        const _SkeletonBar(height: 14),
        const SizedBox(height: 10),
        const _SkeletonBar(width: 220, height: 14),
        const SizedBox(height: 18),
        _GuideCard(
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: ChaerokColors.border,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: ChaerokSpacing.sm),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SkeletonBar(width: 140, height: 14),
                  SizedBox(height: ChaerokSpacing.xs),
                  _SkeletonBar(width: 100, height: 12),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: ChaerokSpacing.md),
        Center(
          child: Text(
            '역사 이야기를 불러오는 중이에요',
            style: ChaerokTypography.caption.copyWith(
              color: ChaerokColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  const _SkeletonBar({required this.height, this.width});

  final double height;
  final double? width;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width ?? double.infinity,
      height: height,
      decoration: BoxDecoration(
        color: ChaerokColors.border,
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }
}

/// 3줄까지 보여 주고, 넘치면 「더 보기」로 펼친다.
class _ExpandableText extends StatefulWidget {
  const _ExpandableText(this.text);

  final String text;

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  static const _collapsedLines = 3;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final style = ChaerokTypography.bodyMedium.copyWith(
      color: ChaerokColors.textSecondary,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: _collapsedLines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final overflows = painter.didExceedMaxLines;
        painter.dispose();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.text,
              style: style,
              maxLines: _expanded ? null : _collapsedLines,
              overflow: _expanded ? null : TextOverflow.ellipsis,
            ),
            if (overflows)
              TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 44),
                  foregroundColor: ChaerokColors.primaryDark,
                ),
                child: Text(
                  _expanded ? '접기' : '더 보기',
                  style: ChaerokTypography.caption,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({required this.child, this.padding, this.onTap});

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(ChaerokRadius.lg);
    return Material(
      color: ChaerokColors.background,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: ChaerokColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding ?? const EdgeInsets.all(ChaerokSpacing.md),
          child: child,
        ),
      ),
    );
  }
}

class _IconCircle extends StatelessWidget {
  const _IconCircle({required this.icon, this.muted = false});

  final IconData icon;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: muted ? ChaerokColors.border : ChaerokColors.sageLight,
        shape: BoxShape.circle,
      ),
      child: Icon(
        icon,
        size: 20,
        color: muted ? ChaerokColors.textSecondary : ChaerokColors.primaryDark,
      ),
    );
  }
}

class _CardTexts extends StatelessWidget {
  const _CardTexts({
    required this.title,
    required this.subtitle,
    this.muted = false,
  });

  final String title;
  final String subtitle;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final color = muted
        ? ChaerokColors.textSecondary
        : ChaerokColors.textPrimary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: _bodyMediumBold.copyWith(color: color)),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: ChaerokTypography.caption.copyWith(
            color: ChaerokColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// Case 1 — 오디오 카드 (Figma `Odii 오디오 카드 (AUDIO_AVAILABLE)`).
class _AudioCard extends StatelessWidget {
  const _AudioCard({
    required this.content,
    required this.onPlay,
    required this.onReadScript,
  });

  final HeritageAudioContent content;
  final ValueChanged<OdiiAudioGuideResponse>? onPlay;
  final VoidCallback? onReadScript;

  @override
  Widget build(BuildContext context) {
    final onPlay = this.onPlay;
    return _GuideCard(
      padding: const EdgeInsets.fromLTRB(
        ChaerokSpacing.md,
        ChaerokSpacing.md,
        ChaerokSpacing.md,
        ChaerokSpacing.sm,
      ),
      child: Column(
        children: [
          Row(
            children: [
              const _IconCircle(icon: Icons.headphones),
              const SizedBox(width: ChaerokSpacing.sm),
              Expanded(
                child: _CardTexts(
                  title: '역사 이야기 듣기',
                  subtitle:
                      'Odii 오디오 가이드 · ${formatPlayTime(content.audio.playTime)}',
                ),
              ),
              if (onPlay != null)
                IconButton.filled(
                  tooltip: '역사 이야기 재생',
                  onPressed: () => onPlay(content.audio),
                  style: IconButton.styleFrom(
                    backgroundColor: ChaerokColors.primaryDark,
                    foregroundColor: Colors.white,
                    fixedSize: const Size.square(44),
                  ),
                  icon: const Icon(Icons.play_arrow),
                ),
            ],
          ),
          if (onReadScript != null) ...[
            const SizedBox(height: ChaerokSpacing.sm),
            const Divider(height: 1, color: ChaerokColors.border),
            InkWell(
              onTap: onReadScript,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(
                  children: [
                    const Icon(
                      Icons.article,
                      size: 16,
                      color: ChaerokColors.primaryDark,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '해설 글로 읽기',
                        style: ChaerokTypography.bodyMedium.copyWith(
                          color: ChaerokColors.primaryDark,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: ChaerokColors.textPrimary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Case 2 — 대본만 있는 카드 (Figma `Odii 해설 카드 (Case 2 대본만)`).
class _ScriptCard extends StatelessWidget {
  const _ScriptCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _GuideCard(
      onTap: onTap,
      child: const Row(
        children: [
          _IconCircle(icon: Icons.article),
          SizedBox(width: ChaerokSpacing.sm),
          Expanded(
            child: _CardTexts(
              title: '해설 글로 읽기',
              subtitle: 'Odii 해설 · 이 장소는 오디오 없이 글로 제공돼요',
            ),
          ),
          Icon(Icons.chevron_right, size: 20, color: ChaerokColors.textPrimary),
        ],
      ),
    );
  }
}

/// Case 3 — 오디오·대본 없음 (Figma `Odii 오디오 카드 (AUDIO_UNAVAILABLE)`).
class _NoAudioCard extends StatelessWidget {
  const _NoAudioCard({required this.hasOverview});

  final bool hasOverview;

  @override
  Widget build(BuildContext context) {
    return _GuideCard(
      child: Row(
        children: [
          const _IconCircle(icon: Icons.headphones, muted: true),
          const SizedBox(width: ChaerokSpacing.sm),
          Expanded(
            child: _CardTexts(
              title: '오디오 해설이 없는 장소예요',
              subtitle: hasOverview
                  ? '위의 역사 이야기로 장소를 알아보세요. 방문 인증과 촬영은 그대로 이용할 수 있어요.'
                  : '방문 인증과 촬영은 그대로 이용할 수 있어요.',
              muted: true,
            ),
          ),
        ],
      ),
    );
  }
}

/// 재생 시간을 `m:ss`로 표시한다 (예: 272초 → `4:32`).
String formatPlayTime(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
